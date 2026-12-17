#include <stdio.h>
#include <stdlib.h>
#include <unistd.h>
#include <openssl/ssl.h>

static int observe(SSL *ssl)
{
    static int completed;
    const char *gate = getenv("WAIT_FOR_REFRESH");
    if (completed == 1) {
        int n = 0;
        fprintf(stderr, "WAITING session=%d\n", SSL_get_session(ssl) != NULL);
        fflush(stderr);
        while (gate && access(gate, F_OK) && n++ < 1200) usleep(100000);
        if (gate && access(gate, F_OK)) _exit(111);
        completed++;
    }
    const char *sni = SSL_get_servername(ssl, TLSEXT_NAMETYPE_host_name);
    const char *ref = X509_VERIFY_PARAM_get0_host(SSL_get0_param(ssl), 0);
    fprintf(stderr, "HELLO sni=%s ref=%s\n", sni ? sni : "-", ref ? ref : "-");
    int rc = SSL_connect(ssl);
    if (rc == 1) {
        fprintf(stderr, "CONNECTED reused=%d version=%s\n", SSL_session_reused(ssl), SSL_get_version(ssl));
        completed++;
    }
    return rc;
}
__attribute__((used, section("__DATA,__interpose")))
static struct { int (*replacement)(SSL *); int (*original)(SSL *); }
hook = {observe, SSL_connect};
