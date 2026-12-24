/* The door between the app and LAME (LGPL, https://lame.sourceforge.io), which writes MP3. */
#include <jni.h>
#include <stdint.h>
#include "lame.h"
#define F(n) Java_com_abhicreations_procut_Mp3_##n
JNIEXPORT jlong JNICALL F(open)(JNIEnv *e, jobject o, jint rate, jint kbps) {
    lame_t g = lame_init();
    if (!g) return 0;
    lame_set_in_samplerate(g, rate); lame_set_out_samplerate(g, rate); lame_set_num_channels(g, 2);
    lame_set_brate(g, kbps); lame_set_VBR(g, vbr_off); lame_set_quality(g, 2);
    lame_set_mode(g, kbps >= 192 ? STEREO : JOINT_STEREO); lame_set_bWriteVbrTag(g, 0);
    if (lame_init_params(g) < 0) { lame_close(g); return 0; }
    return (jlong)(intptr_t)g;
}
JNIEXPORT jint JNICALL F(put)(JNIEnv *e, jobject o, jlong h, jshortArray in, jint frames, jbyteArray out) {
    jshort *a = (*e)->GetShortArrayElements(e, in, 0); jbyte *b = (*e)->GetByteArrayElements(e, out, 0);
    int n = lame_encode_buffer_interleaved((lame_t)(intptr_t)h, a, frames, (unsigned char *)b, (*e)->GetArrayLength(e, out));
    (*e)->ReleaseShortArrayElements(e, in, a, JNI_ABORT); (*e)->ReleaseByteArrayElements(e, out, b, 0);
    return n;
}
JNIEXPORT jint JNICALL F(end)(JNIEnv *e, jobject o, jlong h, jbyteArray out) {
    jbyte *b = (*e)->GetByteArrayElements(e, out, 0);
    int n = lame_encode_flush((lame_t)(intptr_t)h, (unsigned char *)b, (*e)->GetArrayLength(e, out));
    (*e)->ReleaseByteArrayElements(e, out, b, 0); lame_close((lame_t)(intptr_t)h);
    return n;
}
