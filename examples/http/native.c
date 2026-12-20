#include <curl/curl.h>
#include <string.h>

// A single in-flight GET. Keep a small preview and cap the transfer.
static CURLM *multi;
static CURL *request;
static char preview[221];
static size_t total;
static size_t receive(char *data, size_t size, size_t count, void *context) {
    size_t n=size*count;
    if (n > 1024*1024-total) return 0;
    for(size_t i=0;i<n && total+i<sizeof(preview)-1;i++) {
        unsigned char ch=data[i];
        preview[total+i]=ch>=32 && ch<127 ? ch : ' ';
    }
    total+=n;
    return n;
}
void http_close(void) {
    if (multi && request) curl_multi_remove_handle(multi,request);
    if (request) curl_easy_cleanup(request);
    if (multi) curl_multi_cleanup(multi);
    request=NULL;
    multi=NULL;
}
int http_open(const char *url) {
    http_close();
    memset(preview,0,sizeof(preview));
    total=0;
    multi=curl_multi_init();
    request=curl_easy_init();
    if (!multi || !request) goto error;
    if (curl_easy_setopt(request,CURLOPT_URL,url)!=CURLE_OK ||
        curl_easy_setopt(request,CURLOPT_PROTOCOLS_STR,"http,https")!=CURLE_OK ||
        curl_easy_setopt(request,CURLOPT_TIMEOUT,12L)!=CURLE_OK ||
        curl_easy_setopt(request,CURLOPT_USERAGENT,"VID-demo/1.0")!=CURLE_OK ||
        curl_easy_setopt(request,CURLOPT_WRITEFUNCTION,receive)!=CURLE_OK ||
        curl_multi_add_handle(multi,request)!=CURLM_OK) goto error;
    return 1;
error:
    http_close();
    return 0;
}
int http_poll(void) {
    int running=0, remaining=0;
    if (curl_multi_perform(multi,&running)!=CURLM_OK) return -1;
    if (running) return 0;
    CURLMsg *msg=curl_multi_info_read(multi,&remaining);
    long code=0;
    if (!msg || msg->msg!=CURLMSG_DONE || msg->data.result!=CURLE_OK ||
        curl_easy_getinfo(request,CURLINFO_RESPONSE_CODE,&code)!=CURLE_OK || !code) return -1;
    return (int)code;
}
const char *http_preview(void) {return preview;}
