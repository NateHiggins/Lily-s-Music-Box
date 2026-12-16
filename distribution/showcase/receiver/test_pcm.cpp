// Synthetic samples only. No Windows APIs and no extension linkage.
#include "pcm_window.hpp"
#include <cassert>

int main() {
    PcmWindow window;
    uint8_t out[PcmWindow::max_bytes] = {};
    int recycled = 0;
    auto requeue = [&recycled](int index) {
        assert(index == recycled % PcmWindow::packets);
        ++recycled;
        return true;
    };
    assert(!window.complete(0, 0));
    assert(!window.complete(0, 3));
    assert(!window.complete(0, PcmWindow::packet_bytes + 2));
    assert(window.read(10, out, sizeof out, requeue) == 0);
    for (int n = 0; n < PcmWindow::packets; ++n) {
        for (int j = 0; j < PcmWindow::packet_bytes; j += 2) {
            window.ring[n].data[j] = uint8_t(j / 2);
            window.ring[n].data[j + 1] = uint8_t(128 + n);
        }
        assert(window.complete(n, PcmWindow::packet_bytes));
    }
    assert(window.read(20, out, 2, requeue) == 2);
    assert(recycled == 0 && out[0] == 0 && out[1] == 128);
    assert(window.read(25, out, sizeof out, requeue) == PcmWindow::max_bytes - 2);
    assert(recycled == PcmWindow::packets && window.head == 0);
    assert(out[0] == 1 && out[1] == 128 && out[PcmWindow::packet_bytes - 1] == 129);
    assert(window.read(30, out, sizeof out, requeue) == 0);

    // A previously partial block, a rendering stall and a fresh packet.
    assert(window.complete(0, 10));
    assert(window.read(40, out, 6, requeue) == 6);
    assert(window.complete(0, 10));
    assert(window.complete(1, 4));
    assert(window.read(230, out, sizeof out, requeue) == 0);
    assert(window.complete(2, 4));
    assert(window.read(240, out, sizeof out, requeue) == 4 && out[1] == 130);
    assert(window.complete(3, 4));
    assert(window.read(250, out, sizeof out, [](int) { return false; }) == -1);
}
