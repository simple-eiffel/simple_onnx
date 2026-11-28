# simple_onnx

[Documentation](https://simple-eiffel.github.io/simple_onnx/) •
[GitHub](https://github.com/simple-eiffel/simple_onnx) •
[Issues](https://github.com/simple-eiffel/simple_onnx/issues)

![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)
![Eiffel 25.02](https://img.shields.io/badge/Eiffel-25.02-purple.svg)
![DBC: Contracts](https://img.shields.io/badge/DBC-Contracts-green.svg)
![Windows: tests pass](https://img.shields.io/badge/Windows-tests%20pass-0078D6?logo=windows&logoColor=white) ![Linux: tests pass](https://img.shields.io/badge/Linux-tests%20pass-FCC624?logo=linux&logoColor=black) ![macOS: tests pass](https://img.shields.io/badge/macOS-tests%20pass-000000?logo=apple&logoColor=white)

ONNX Runtime wrapper for Eiffel inference without Python dependency.

Part of the [Simple Eiffel](https://github.com/simple-eiffel) ecosystem.

## Status

✅ **Production Ready** — v1.3.0
- 14+ tests passing, 100% pass rate
- Type-safe tensor manipulation, multi-execution providers, SCOOP compatible
- Design by Contract throughout (91+ contract clauses)

## Quick Start

```eiffel
local
    onnx: SIMPLE_ONNX
    model: ONNX_MODEL
    session: ONNX_SESSION
    tensor: ONNX_TENSOR
    result: ONNX_RESULT
do
    create onnx.make
    model := onnx.load_model ("model.onnx")
    session := onnx.create_session (model)
    tensor := onnx.create_tensor_float32 (shape)
    result := session.execute (tensor)
    if result.is_success then
        process (result.output_tensor)
    end
end
```

For complete documentation, see [our docs site](https://simple-eiffel.github.io/simple_onnx/).

## Features

- Direct ONNX Runtime C API integration (inline C externals)
- Type-safe tensors (float32, int32, int64, bool, float16)
- Multi-execution providers (CPU, CUDA, TensorRT, CoreML)
- GPU plug-in execution providers (register a provider library, list its devices, strict no-fallback sessions)
- Immutable tensor design prevents state corruption
- XOR result pattern (success OR failure, never both)
- SCOOP compatible for concurrent/parallel use
- Void-safe (void_safety="all" enforced)
- Design by Contract verification (pre/post/invariant)

For details, see the [User Guide](https://simple-eiffel.github.io/simple_onnx/user-guide.html).

## GPU plug-in providers

ONNX Runtime 1.22 and later can load an execution provider from a separate library, a
"plug-in", and list the devices it offers. simple_onnx wraps that route. It was proved with
NVIDIA's TensorRT for RTX plug-in (`NvTensorRTRTXExecutionProvider`, ABI v0.5.0), which ran
Beat This! on a GeForce RTX 5070 Ti about 30 times faster than the processor with the same
output (largest difference 0.13 percent of the peak).

```eiffel
local
    onnx: SIMPLE_ONNX
    session: ONNX_SESSION
    inputs: ARRAYED_LIST [TUPLE [name: STRING; tensor: ONNX_TENSOR]]
    result: ONNX_RESULT
do
    create onnx.make
    onnx.environment.register_provider_library ("nv_rtx", plug_in_folder + "\onnxruntime_providers_nv_tensorrt_rtx.dll")
    if onnx.environment.last_call_succeeded and then attached onnx.environment.ep_device_named
            ({ONNX_PROVIDER}.nv_tensorrt_rtx_provider) as device
    then
        create session.make (model, onnx.environment)
        session.use_ep_device (device)
        session.set_provider_option ("nv_runtime_cache_path", cache_folder)  -- keeps the built engine
        session.set_free_dimension ("windows", 1)          -- every symbolic input dimension
        session.set_free_dimension ("frames", 1500)
        session.set_cpu_fallback_allowed (False)          -- strict: fail rather than fall back
        session.load
        if session.is_loaded then
            result := session.execute_all (inputs, <<"beat", "downbeat">>)   -- every output
        else
            print (session.last_error)                    -- ONNX Runtime's own message
        end
    else
        print (onnx.environment.last_error)
    end
end
```

- `ONNX_ENVIRONMENT.register_provider_library` / `unregister_provider_library` register a
  library and refresh `ep_devices` (a list of `ONNX_EP_DEVICE`: `ep_name`, `ep_vendor`,
  `device_vendor`, `device_type`, `is_cpu`, `is_gpu`, `is_npu`). Failures set
  `last_call_succeeded` False and `last_error`; they do not crash. `available_providers` also
  lists every device's provider name.
- **On Windows registration calls `SetDllDirectoryW` with the plug-in's folder**, because the
  plug-in's sibling DLLs live there. That setting is process-wide.
- A plug-in engine build needs every symbolic input dimension pinned (`set_free_dimension`);
  without it the build fails. The first load of a model builds the engine (6 to 17 seconds
  measured); `nv_runtime_cache_path` cuts later loads by roughly 40 percent.
- `ONNX_SESSION.execute_all` returns every requested output in `ONNX_RESULT.output_tensors`
  (`execute_multi` still returns only the first).
- `active_provider_name` and `is_strict` report what the session runs on.
- `supports_plugin_providers` is False when the compiled headers are older than API version 22;
  registration then fails with "not supported by this ONNX Runtime".
- The tests `test_execute_all_two_outputs` and `test_gpu_plugin_matches_processor` run when
  `SIMPLE_ONNX_TEST_BEAT_MODEL` names beat_this.onnx and (for the GPU test)
  `SIMPLE_ONNX_TRT_RTX_DIR` names the plug-in folder; otherwise they print SKIPPED and pass.
- The plug-in is about 285 MB unpacked. Keep it outside the repository.

## Installation

Add to your ECF:

```xml
<library name="simple_onnx" location="$SIMPLE_EIFFEL/simple_onnx/simple_onnx.ecf"/>
```

### ONNX Runtime on Windows

`lib/onnxruntime/` (not in git) holds ONNX Runtime **1.32.0**, CPU, from Microsoft's NuGet
package `Microsoft.ML.OnnxRuntime` 1.32.0 (published 2026-11-13; package SHA-512 as NuGet's
catalog publishes it; both DLLs Authenticode-signed by Microsoft Corporation). To rebuild it,
unzip the `.nupkg` and copy:

| From the package | To `lib/onnxruntime/` |
|---|---|
| `build/native/include/*` | `include/` |
| `runtimes/win-x64/native/onnxruntime.lib`, `onnxruntime_providers_shared.lib` | `lib/` |
| `runtimes/win-x64/native/onnxruntime.dll`, `onnxruntime_providers_shared.dll` | `bin/` |
| `LICENSE`, `ThirdPartyNotices.txt` | `.` |

- **Ship `onnxruntime.dll` beside your exe.** Windows 11 has its own, older
  `System32\onnxruntime.dll` (1.17.1), and Windows searches System32 before PATH. Built
  against these headers, that copy has no API version 32: `ONNX_ENVIRONMENT.is_ready` is then
  False and `ONNX_SESSION.load` leaves `is_loaded` False. `ec.sh run` copies it beside test
  exes for this reason.
- **One copy for the fleet.** simple_speech's sherpa-onnx folders and simple_scholar's `bin/`
  carry byte-identical copies of these two DLLs. Change them here first, then copy.
  sherpa-onnx-c-api.dll imports `onnxruntime.dll` by ordinal 1 (`OrtGetApiBase` in every
  version so far); check it again whenever the DLL changes.

## License

MIT License - See LICENSE file

## Support

- **Docs:** https://simple-eiffel.github.io/simple_onnx/
- **GitHub:** https://github.com/simple-eiffel/simple_onnx
- **Issues:** https://github.com/simple-eiffel/simple_onnx/issues
