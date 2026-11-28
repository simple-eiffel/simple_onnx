/*
 * onnx_plugin.h - static helpers for plug-in execution providers, session options,
 * error messages and multi-output runs. Included by inline C externals of
 * ONNX_ENVIRONMENT, ONNX_EP_DEVICE and ONNX_SESSION.
 *
 * The plug-in execution provider API (RegisterExecutionProviderLibrary, GetEpDevices,
 * SessionOptionsAppendExecutionProvider_V2, the EpDevice_* accessors) arrived in
 * ONNX Runtime 1.22 (each entry in onnxruntime_c_api.h says "since Version 1.22").
 * Older headers get stubs that report "not supported by this ONNX Runtime".
 *
 * Copyright (c) 2026 Larry Rix - MIT License
 */

#ifndef ONNX_PLUGIN_H
#define ONNX_PLUGIN_H

#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "onnx_path.h"

#if ORT_API_VERSION >= 22
#define ONNX_PLUGIN_SUPPORTED 1
#else
#define ONNX_PLUGIN_SUPPORTED 0
#endif

#define ONNX_NOT_SUPPORTED "not supported by this ONNX Runtime"

/* Copy a message into the caller buffer, always NUL terminated. */
static void onnx_set_message(char* buf, int cap, const char* msg)
{
    if (buf == NULL || cap <= 0) return;
    if (msg == NULL || msg[0] == '\0') msg = "unknown ONNX Runtime error";
    strncpy(buf, msg, (size_t)(cap - 1));
    buf[cap - 1] = '\0';
}

/* Keep a status message in buf and release the status. Returns 1 when st was an error, else 0. */
static int onnx_take_status(const OrtApi* api, OrtStatus* st, char* buf, int cap)
{
    if (st == NULL) return 0;
    onnx_set_message(buf, cap, api->GetErrorMessage(st));
    api->ReleaseStatus(st);
    return 1;
}

static int onnx_plugin_supported(void)
{
    return ONNX_PLUGIN_SUPPORTED;
}

#if defined(_WIN32) || defined(EIF_WINDOWS)
static wchar_t* onnx_widen(const char* utf8)
{
    int wlen = MultiByteToWideChar(CP_UTF8, 0, utf8, -1, NULL, 0);
    wchar_t* w;
    if (wlen <= 0) return NULL;
    w = (wchar_t*)malloc((size_t)wlen * sizeof(wchar_t));
    if (w != NULL) MultiByteToWideChar(CP_UTF8, 0, utf8, -1, w, wlen);
    return w;
}
#endif

/* Register a plug-in library. Returns 1 on success, 0 on failure (message in buf).
 * On Windows the library folder is first made the process-wide DLL search folder
 * (SetDllDirectoryW), because a plug-in keeps its sibling DLLs there. */
static int onnx_register_library(const OrtApi* api, OrtEnv* env, const char* name, const char* utf8_path, char* buf, int cap)
{
#if ONNX_PLUGIN_SUPPORTED
    OrtStatus* st;
#if defined(_WIN32) || defined(EIF_WINDOWS)
    wchar_t* wpath = onnx_widen(utf8_path);
    size_t i, last = (size_t)-1;
    if (wpath == NULL) { onnx_set_message(buf, cap, "invalid library path"); return 0; }
    for (i = 0; wpath[i] != L'\0'; i++) {
        if (wpath[i] == L'\\' || wpath[i] == L'/') last = i;
    }
    if (last != (size_t)-1 && last > 0) {
        wchar_t* wdir = (wchar_t*)malloc((last + 1) * sizeof(wchar_t));
        if (wdir != NULL) {
            memcpy(wdir, wpath, last * sizeof(wchar_t));
            wdir[last] = L'\0';
            SetDllDirectoryW(wdir);
            free(wdir);
        }
    }
    st = api->RegisterExecutionProviderLibrary(env, name, wpath);
    free(wpath);
#else
    st = api->RegisterExecutionProviderLibrary(env, name, utf8_path);
#endif
    return onnx_take_status(api, st, buf, cap) ? 0 : 1;
#else
    onnx_set_message(buf, cap, ONNX_NOT_SUPPORTED);
    return 0;
#endif
}

static int onnx_unregister_library(const OrtApi* api, OrtEnv* env, const char* name, char* buf, int cap)
{
#if ONNX_PLUGIN_SUPPORTED
    return onnx_take_status(api, api->UnregisterExecutionProviderLibrary(env, name), buf, cap) ? 0 : 1;
#else
    onnx_set_message(buf, cap, ONNX_NOT_SUPPORTED);
    return 0;
#endif
}

static int onnx_ep_device_count(const OrtApi* api, OrtEnv* env)
{
#if ONNX_PLUGIN_SUPPORTED
    const OrtEpDevice* const* devs = NULL;
    size_t n = 0;
    OrtStatus* st = api->GetEpDevices(env, &devs, &n);
    if (st != NULL) { api->ReleaseStatus(st); return 0; }
    return (int)n;
#else
    return 0;
#endif
}

static const void* onnx_ep_device_at(const OrtApi* api, OrtEnv* env, int index)
{
#if ONNX_PLUGIN_SUPPORTED
    const OrtEpDevice* const* devs = NULL;
    size_t n = 0;
    OrtStatus* st = api->GetEpDevices(env, &devs, &n);
    if (st != NULL) { api->ReleaseStatus(st); return NULL; }
    if (index < 0 || (size_t)index >= n) return NULL;
    return (const void*)devs[index];
#else
    return NULL;
#endif
}

static const char* onnx_ep_device_ep_name(const OrtApi* api, const void* dev)
{
#if ONNX_PLUGIN_SUPPORTED
    return api->EpDevice_EpName((const OrtEpDevice*)dev);
#else
    return NULL;
#endif
}

static const char* onnx_ep_device_ep_vendor(const OrtApi* api, const void* dev)
{
#if ONNX_PLUGIN_SUPPORTED
    return api->EpDevice_EpVendor((const OrtEpDevice*)dev);
#else
    return NULL;
#endif
}

static const char* onnx_ep_device_hw_vendor(const OrtApi* api, const void* dev)
{
#if ONNX_PLUGIN_SUPPORTED
    return api->HardwareDevice_Vendor(api->EpDevice_Device((const OrtEpDevice*)dev));
#else
    return NULL;
#endif
}

/* 0 processor, 1 GPU, 2 NPU (OrtHardwareDeviceType); -1 when unsupported. */
static int onnx_ep_device_hw_type(const OrtApi* api, const void* dev)
{
#if ONNX_PLUGIN_SUPPORTED
    return (int)api->HardwareDevice_Type(api->EpDevice_Device((const OrtEpDevice*)dev));
#else
    return -1;
#endif
}

/* Build session options from everything the caller set, then create the session.
 * Returns the session, or NULL with ONNX Runtime message in buf. A NULL device means the
 * processor (the default). */
static OrtSession* onnx_create_session_ex(const OrtApi* api, OrtEnv* env, const char* utf8_path, int opt_level,
    const void* device, const char** pkeys, const char** pvals, int npo,
    const char** dnames, const int64_t* dvals, int nd,
    const char** ckeys, const char** cvals, int nc,
    char* buf, int cap)
{
    OrtSessionOptions* opts = NULL;
    OrtSession* session = NULL;
    GraphOptimizationLevel level = ORT_ENABLE_EXTENDED;
    int i;

    if (onnx_take_status(api, api->CreateSessionOptions(&opts), buf, cap)) return NULL;
    switch (opt_level) {
        case 0: level = ORT_DISABLE_ALL; break;
        case 1: level = ORT_ENABLE_BASIC; break;
        case 2: level = ORT_ENABLE_EXTENDED; break;
        default: level = ORT_ENABLE_ALL; break;
    }
    api->ReleaseStatus(api->SetSessionGraphOptimizationLevel(opts, level));
    for (i = 0; i < nd; i++) {
        if (onnx_take_status(api, api->AddFreeDimensionOverrideByName(opts, dnames[i], dvals[i]), buf, cap)) goto fail;
    }
    for (i = 0; i < nc; i++) {
        if (onnx_take_status(api, api->AddSessionConfigEntry(opts, ckeys[i], cvals[i]), buf, cap)) goto fail;
    }
    if (device != NULL) {
#if ONNX_PLUGIN_SUPPORTED
        const OrtEpDevice* d = (const OrtEpDevice*)device;
        if (onnx_take_status(api, api->SessionOptionsAppendExecutionProvider_V2(opts, env, &d, 1,
                npo > 0 ? pkeys : NULL, npo > 0 ? pvals : NULL, (size_t)(npo > 0 ? npo : 0)), buf, cap)) goto fail;
#else
        onnx_set_message(buf, cap, ONNX_NOT_SUPPORTED);
        goto fail;
#endif
    }
    if (onnx_take_status(api, onnx_create_session(api, env, utf8_path, opts, &session), buf, cap)) goto fail;
    api->ReleaseSessionOptions(opts);
    return session;
fail:
    api->ReleaseSessionOptions(opts);
    return NULL;
}

/* Run and hand back every requested output in outs (nout slots). 1 on success, 0 on failure. */
static int onnx_run_all(const OrtApi* api, OrtSession* session, const char** in_names, const OrtValue** ins, int nin,
    const char** out_names, int nout, OrtValue** outs, char* buf, int cap)
{
    int i;
    for (i = 0; i < nout; i++) outs[i] = NULL;
    if (onnx_take_status(api, api->Run(session, NULL, in_names, ins, (size_t)nin, out_names, (size_t)nout, outs), buf, cap)) {
        for (i = 0; i < nout; i++) {
            if (outs[i] != NULL) { api->ReleaseValue(outs[i]); outs[i] = NULL; }
        }
        return 0;
    }
    return 1;
}

#endif /* ONNX_PLUGIN_H */
