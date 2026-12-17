#include <curl/curl.h>
#include <mach-o/dyld.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

int main(int argc, char **argv) {
  CURL *handle;
  CURLcode status = CURLE_OK;
  char error[CURL_ERROR_SIZE] = {0};
  uint32_t i;
  if (curl_global_init(CURL_GLOBAL_DEFAULT)) return 100;
  fprintf(stderr, "libcurl/%s\n", curl_version_info(CURLVERSION_NOW)->version);
  fprintf(stderr, "%s\n", curl_version_info(CURLVERSION_NOW)->ssl_version);
  for (i = 0; i < _dyld_image_count(); ++i) {
    const char *image = _dyld_get_image_name(i);
    char *path = image ? realpath(image, NULL) : NULL;
    if (path) fprintf(stderr, "%s\n", path);
    free(path);
  }
  handle = curl_easy_init();
  if (!handle) return 101;
#define SET(opt, value) if ((status = curl_easy_setopt(handle, opt, value))) goto done
  if (argc > 1) {
    SET(CURLOPT_ERRORBUFFER, error);
    SET(CURLOPT_URL, argv[1]);
    SET(CURLOPT_TIMEOUT, 60L);
    SET(CURLOPT_NOPROXY, "*");
    SET(CURLOPT_PROTOCOLS_STR, "https");
    SET(CURLOPT_REDIR_PROTOCOLS_STR, "https");
    SET(CURLOPT_FOLLOWLOCATION, 1L);
    SET(CURLOPT_FAILONERROR, 1L);
    if (argc > 2) SET(CURLOPT_CAINFO, argv[2]);
    if (getenv("CURL_PROBE_REPEAT")) {
      SET(CURLOPT_VERBOSE, 1L);
      status = curl_easy_perform(handle);
      if (status) goto done;
    }
    status = curl_easy_perform(handle);
  }
done:
  if (status) fprintf(stderr, "%s\n", error);
  curl_easy_cleanup(handle);
  curl_global_cleanup();
  return status;
}
