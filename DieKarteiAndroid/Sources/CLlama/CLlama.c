// llama.cpp's C API for the Android app. The headers in include/ and the libraries in
// Vendor/llama/arm64-v8a come from scripts/build_llama_android.sh (pinned llama.cpp commit).
// SwiftPM needs one source file in a C target; this is it. It also holds the app's own small
// numeric helper for the scorer (include/kartei_scoring.h).

#include <math.h>
#include "kartei_scoring.h"

void kartei_log_probs(const float * row, int32_t n_vocab, const int32_t * targets, int32_t n_targets, double * out) {
    if (n_vocab <= 0) {
        for (int32_t t = 0; t < n_targets; t++) out[t] = -INFINITY;
        return;
    }
    float max = row[0];
    for (int32_t i = 1; i < n_vocab; i++) {
        if (row[i] > max) max = row[i];
    }
    double sum = 0;
    for (int32_t i = 0; i < n_vocab; i++) {
        sum += exp((double) (row[i] - max));
    }
    const double log_norm = (double) max + log(sum);
    for (int32_t t = 0; t < n_targets; t++) {
        const int32_t id = targets[t];
        out[t] = (id >= 0 && id < n_vocab) ? (double) row[id] - log_norm : -INFINITY;
    }
}
