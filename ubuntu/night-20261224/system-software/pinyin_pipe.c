#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <stdbool.h>
#include <ctype.h>
#include <stddef.h>

typedef struct _pinyin_context_t pinyin_context_t;
typedef struct _pinyin_instance_t pinyin_instance_t;
typedef struct _lookup_candidate_t lookup_candidate_t;

extern pinyin_context_t *pinyin_init(const char *systemdir, const char *userdir);
extern void pinyin_fini(pinyin_context_t *context);
extern bool pinyin_load_phrase_library(pinyin_context_t *context, unsigned char index);
extern pinyin_instance_t *pinyin_alloc_instance(pinyin_context_t *context);
extern void pinyin_free_instance(pinyin_instance_t *instance);
extern bool pinyin_reset(pinyin_instance_t *instance);
extern size_t pinyin_parse_more_full_pinyins(pinyin_instance_t *instance, const char *pinyins);
extern bool pinyin_guess_candidates(pinyin_instance_t *instance, size_t offset, unsigned int sort_option);
extern bool pinyin_guess_sentence(pinyin_instance_t *instance);
extern bool pinyin_get_sentence(pinyin_instance_t *instance, unsigned char index, char **sentence);
extern bool pinyin_get_n_candidate(pinyin_instance_t *instance, unsigned int *num);
extern bool pinyin_get_candidate(pinyin_instance_t *instance, unsigned int index, lookup_candidate_t **candidate);
extern bool pinyin_get_candidate_string(pinyin_instance_t *instance, lookup_candidate_t *candidate, const char **utf8_str);

static void emit(const char *s, char **seen, int *nseen) {
    if (!s || !*s) return;
    for (int i = 0; i < *nseen; i++) if (strcmp(seen[i], s) == 0) return;
    if (*nseen < 64) {
        seen[*nseen] = strdup(s);
        (*nseen)++;
        puts(s);
    }
}

int main(void) {
    char input[256];
    if (!fgets(input, sizeof(input), stdin)) return 0;
    char clean[256]; int n = 0;
    for (char *p = input; *p && n < (int)sizeof(clean)-1; p++) {
        unsigned char c = (unsigned char)*p;
        if (c == '\n' || c == '\r') break;
        if (isalpha(c)) clean[n++] = (char)tolower(c);
        else if (c == '\'' && n > 0) clean[n++] = '\'';
    }
    clean[n] = 0;
    if (n == 0) return 0;
    pinyin_context_t *ctx = pinyin_init("/usr/lib/aarch64-linux-gnu/libpinyin/data", "/tmp/pinyin-pipe");
    if (!ctx) return 1;
    /* Merged dictionary contains base + opengram; load phrase libraries 1..6 best-effort. */
    for (unsigned char i = 1; i <= 6; i++) pinyin_load_phrase_library(ctx, i);
    pinyin_instance_t *inst = pinyin_alloc_instance(ctx);
    if (!inst) { pinyin_fini(ctx); return 1; }
    char *seen[64]; int nseen = 0;
    pinyin_reset(inst);
    size_t parsed = pinyin_parse_more_full_pinyins(inst, clean);
    if (parsed > 0) {
        pinyin_guess_sentence(inst);
        char *sent = NULL;
        if (pinyin_get_sentence(inst, 0, &sent) && sent) emit(sent, seen, &nseen);
        unsigned int sort = 2u | 4u | 8u | 16u;
        if (pinyin_guess_candidates(inst, 0, sort)) {
            unsigned int count = 0;
            if (pinyin_get_n_candidate(inst, &count)) {
                for (unsigned int i = 0; i < count && i < 30; i++) {
                    lookup_candidate_t *cand = NULL;
                    const char *str = NULL;
                    if (pinyin_get_candidate(inst, i, &cand) && cand &&
                        pinyin_get_candidate_string(inst, cand, &str)) emit(str, seen, &nseen);
                }
            }
        }
    }
    for (int i = 0; i < nseen; i++) free(seen[i]);
    pinyin_free_instance(inst);
    pinyin_fini(ctx);
    return 0;
}
