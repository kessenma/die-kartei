// The tutor as a scorer (docs/ON_DEVICE_AI.md ▸ 1): the one numeric loop TutorEngine.score runs
// per logits row. Here in C, built with optimisation even in a debug APK, because a Gemma row is
// 262 144 floats and the scorer reads dozens of rows a gap. Not part of llama.cpp: the app's own.
#pragma once

#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

/// The natural-log probability of each `targets[i]` under the softmax of `row` (`n_vocab` raw
/// logits), written to `out[i]`. The normaliser (log-sum-exp) is summed in double.
void kartei_log_probs(const float * row, int32_t n_vocab, const int32_t * targets, int32_t n_targets, double * out);

#ifdef __cplusplus
}
#endif
