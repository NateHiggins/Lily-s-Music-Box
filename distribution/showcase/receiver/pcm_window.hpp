#pragma once

#include <algorithm>
#include <cstdint>
#include <cstring>

// One bounded queue, shared with the device. Do not accumulate a second
// backlog if rendering stalls or the caller reads less than a whole packet.
struct PcmWindow {
    static constexpr int rate = 16000;
    static constexpr int packet_ms = 20;
    static constexpr int packet_bytes = 2 * rate * packet_ms / 1000;
    static constexpr int packets = 8;
    static constexpr int max_bytes = packets * packet_bytes;
    static constexpr int lifetime_ms = packets * packet_ms;

    struct Packet {
        uint8_t data[packet_bytes] = {};
        int recorded = 0;
        uint64_t ready_since = 0;
    };
    Packet ring[packets] = {};
    int head = 0;
    int offset = 0;
    uint64_t last_poll = 0;

    // Only the driver may write the samples until it marks a packet done.
    // The previous poll is a conservative lower bound on its completion time.
    bool complete(int index, uint32_t bytes) {
        if (!bytes || bytes > packet_bytes || bytes % 2) return false;
        auto &packet = ring[index];
        if (!packet.recorded) {
            packet.ready_since = last_poll;
            packet.recorded = int(bytes);
        }
        return true;
    }

    template<class Requeue>
    int read(uint64_t now, uint8_t *out, int capacity, Requeue requeue) {
        last_poll = now;
        int written = 0;
        for (int i = 0; i < packets && written < capacity; ++i) {
            auto &packet = ring[head];
            if (!packet.recorded) break;
            if (now - packet.ready_since <= lifetime_ms - packet_ms) {
                int count = std::min(capacity - written, packet.recorded - offset);
                std::memcpy(out + written, packet.data + offset, count);
                offset += count;
                written += count;
                if (offset < packet.recorded) break;
            }
            packet.recorded = 0;
            if (!requeue(head)) return -1;
            offset = 0;
            head = (head + 1) % packets;
        }
        return written;
    }
};
