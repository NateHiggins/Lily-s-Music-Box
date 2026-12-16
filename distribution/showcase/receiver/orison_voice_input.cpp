#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/godot.hpp>
#include <godot_cpp/variant/packed_byte_array.hpp>
#include "pcm_window.hpp"

#define NOMINMAX
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <mmsystem.h>

using namespace godot;

// Main-thread only. No callbacks, background service, monitoring or audio bus.
// A newly constructed object owns neither a device nor audio buffers.
class OrisonVoiceInput : public RefCounted {
    GDCLASS(OrisonVoiceInput, RefCounted)

    struct Session {
        HWAVEIN device = nullptr;
        WAVEHDR headers[PcmWindow::packets] = {};
        PcmWindow pcm;
        int prepared = 0;

        bool queue(int index) {
            auto &h = headers[index];
            h.dwBytesRecorded = 0;
            return waveInAddBuffer(device, &h, sizeof h) == MMSYSERR_NOERROR;
        }
    };
    Session *capture = nullptr;

protected:
    static void _bind_methods() {
        ClassDB::bind_method(D_METHOD("open_mic"), &OrisonVoiceInput::open_mic);
        ClassDB::bind_method(D_METHOD("is_open"), &OrisonVoiceInput::is_open);
        ClassDB::bind_method(D_METHOD("close_mic"), &OrisonVoiceInput::close_mic);
        ClassDB::bind_method(D_METHOD("pull_pcm", "max_frames"), &OrisonVoiceInput::pull_pcm);
    }

public:
    ~OrisonVoiceInput() override { close_mic(); }
    bool is_open() const { return capture != nullptr; }

    bool open_mic() {
        if (capture) return true;
        WAVEFORMATEX format = {};
        format.wFormatTag = WAVE_FORMAT_PCM;
        format.nChannels = 1;
        format.nSamplesPerSec = PcmWindow::rate;
        format.nAvgBytesPerSec = 2 * PcmWindow::rate;
        format.nBlockAlign = 2;
        format.wBitsPerSample = 16;
        HWAVEIN device = nullptr;
        if (waveInOpen(&device, WAVE_MAPPER, &format, 0, 0, CALLBACK_NULL) != MMSYSERR_NOERROR)
            return false;
        capture = new Session;
        capture->device = device;
        for (int i = 0; i < PcmWindow::packets; ++i) {
            auto &h = capture->headers[i];
            h.lpData = reinterpret_cast<LPSTR>(capture->pcm.ring[i].data);
            h.dwBufferLength = PcmWindow::packet_bytes;
            if (waveInPrepareHeader(device, &h, sizeof h) != MMSYSERR_NOERROR) {
                close_mic();
                return false;
            }
            ++capture->prepared;
            if (!capture->queue(i)) {
                close_mic();
                return false;
            }
        }
        capture->pcm.last_poll = GetTickCount64();
        if (waveInStart(device) != MMSYSERR_NOERROR) {
            close_mic();
            return false;
        }
        return true;
    }

    void close_mic() {
        if (!capture) return;
        auto *session = capture;
        capture = nullptr;
        // Reset stops input and returns all submitted headers, including
        // partial audio. Nothing from this session survives into the next hold.
        if (waveInReset(session->device) != MMSYSERR_NOERROR) {
            waveInStop(session->device);
            waveInReset(session->device);
        }
        for (int i = 0; i < session->prepared; ++i)
            waveInUnprepareHeader(session->device, &session->headers[i], sizeof(WAVEHDR));
        MMRESULT result = waveInClose(session->device);
        // Never free memory which a broken driver still has queued.
        if (result == WAVERR_STILLPLAYING) return;
        SecureZeroMemory(&session->pcm, sizeof(session->pcm));
        delete session;
    }

    PackedByteArray pull_pcm(int64_t max_frames) {
        PackedByteArray result;
        if (!capture || max_frames < 1) return result;
        auto &pcm = capture->pcm;
        uint64_t now = GetTickCount64();
        for (int i = 0; i < PcmWindow::packets; ++i) {
            const volatile WAVEHDR &h = capture->headers[i];
            if ((h.dwFlags & WHDR_DONE) && !pcm.complete(i, h.dwBytesRecorded)) {
                close_mic();
                return {};
            }
        }
        int capacity = 2 * int(std::min<int64_t>(max_frames, PcmWindow::max_bytes / 2));
        if (result.resize(capacity) != 0) {
            close_mic();
            return {};
        }
        int written = pcm.read(now, result.ptrw(), capacity, [this](int i) {
            return capture->queue(i);
        });
        if (written < 0 || result.resize(written) != 0) {
            close_mic();
            return {};
        }
        return result;
    }
};

static void initialize_receiver(ModuleInitializationLevel level) {
    if (level == MODULE_INITIALIZATION_LEVEL_SCENE) GDREGISTER_CLASS(OrisonVoiceInput);
}
static void uninitialize_receiver(ModuleInitializationLevel) {}
extern "C" GDExtensionBool GDE_EXPORT orison_voice_input_init(
        GDExtensionInterfaceGetProcAddress address, GDExtensionClassLibraryPtr library,
        GDExtensionInitialization *initialization) {
    GDExtensionBinding::InitObject object(address, library, initialization);
    object.register_initializer(initialize_receiver);
    object.register_terminator(uninitialize_receiver);
    object.set_minimum_library_initialization_level(MODULE_INITIALIZATION_LEVEL_SCENE);
    return object.init();
}
