/* Stands in for the two Windows calls agent.ps1 uses to show its Yes/No box, so the real script runs
   unchanged on Linux. The box text goes to $FAKE_BOX_DIR/box-N, and the click is read from
   $FAKE_BOX_DIR/answer: yes, no, timeout or hidden. With no answer file the box stays open. */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

int WTSGetActiveConsoleSessionId(void) { return 1; }

static int show(int session, const char *message, int bytes, int style, int seconds, int *response) {
    const char *dir = getenv("FAKE_BOX_DIR");
    char path[4096], temp[4096], word[16];
    FILE *f;
    if (!dir) return 0;
    for (int n = 1;; n++) {
        snprintf(path, sizeof path, "%s/box-%d", dir, n);
        if (access(path, F_OK) != 0) break;
    }
    snprintf(temp, sizeof temp, "%s/writing", dir);
    if (!(f = fopen(temp, "wb"))) return 0;
    fprintf(f, "session=%d style=%d seconds=%d\n", session, style, seconds);
    for (int i = 0; i + 1 < bytes; i += 2) fputc(message[i + 1] ? '?' : message[i], f);   /* UTF-16 to ASCII */
    fclose(f);
    rename(temp, path);
    snprintf(path, sizeof path, "%s/answer", dir);
    for (;; usleep(50000)) {
        if (!(f = fopen(path, "r"))) continue;
        int got = fscanf(f, "%15s", word);
        fclose(f);
        if (got != 1) continue;
        if (!strcmp(word, "hidden")) return 0;
        *response = !strcmp(word, "yes") ? 6 : !strcmp(word, "timeout") ? 32000 : 7;
        return 1;
    }
}

/* .NET may look for either name. */
int WTSSendMessageW(void *server, int session, const char *title, int titleBytes, const char *message, int bytes,
                    int style, int seconds, int *response, int wait) {
    (void)server; (void)title; (void)titleBytes; (void)wait;
    return show(session, message, bytes, style, seconds, response);
}
int WTSSendMessage(void *server, int session, const char *title, int titleBytes, const char *message, int bytes,
                   int style, int seconds, int *response, int wait) {
    return WTSSendMessageW(server, session, title, titleBytes, message, bytes, style, seconds, response, wait);
}
