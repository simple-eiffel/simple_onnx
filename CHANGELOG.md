# Changelog

All notable changes to this project will be documented in this file.

## [1.3.1] - 2026-12-03

### Fixed
- Linux: the library's linker flag now records ONNX Runtime's folder (`-Wl,-rpath,/opt/onnxruntime/lib`),
  so a program built with simple_onnx finds `libonnxruntime.so.1` when it starts. Without it a client
  (simple_drums) failed at load: "libonnxruntime.so.1: cannot open shared object file".
- `ONNX_TENSOR`: the four ONNX Runtime calls that read an output's rank, element type, element count
  and dimensions now check the status they return (releasing it, and reporting 0 or zeros on a
  failure) instead of ignoring it. GCC warned about each (`-Wunused-result`), and a failing call
  leaked its status.

## [1.3.0] - 2026-11-28

### Added
- Plug-in execution providers (ONNX Runtime 1.22 API), proved by the simple_drums spikes with
  NVIDIA's TensorRT for RTX plug-in (about 30 times faster than the processor on an RTX 5070 Ti,
  output within 0.13 percent of the processor's).
  - New class `ONNX_EP_DEVICE`: one device as ONNX Runtime reports it (`ep_name`, `ep_vendor`,
    `device_vendor`, `device_type`, `is_cpu`, `is_gpu`, `is_npu`).
  - `ONNX_ENVIRONMENT`: `register_provider_library` (on Windows first calls `SetDllDirectoryW`
    with the library's folder, a process-wide setting), `unregister_provider_library`,
    `is_registered`, `registered_libraries`, `ep_devices`, `ep_device_named`,
    `supports_plugin_providers`, `last_call_succeeded`, `last_error`. `available_providers` now
    also lists every device's provider name.
  - `ONNX_SESSION`: `use_ep_device`, `set_provider_option`, `set_free_dimension`,
    `set_config_entry`, `set_cpu_fallback_allowed`, `is_strict`, `active_provider_name`,
    `last_error`, and `execute_all`, which returns every requested output.
  - `ONNX_RESULT.output_tensors` and `make_success_multi`; `output_tensor` stays the first.
  - `ONNX_PROVIDER.nv_tensorrt_rtx_provider`, accepted by `is_valid_provider` and counted by
    `requires_gpu`.
  - `ONNX_ERROR_BUFFER`: the C buffer ONNX Runtime's messages are copied into.
  - Clib/onnx_plugin.h holds the C helpers. Where the headers are older than API version 22 they
    are stubs, `supports_plugin_providers` is False and the new calls fail with "not supported
    by this ONNX Runtime".
- Tests: devices listed, a missing library fails cleanly, session setters, `execute_all` on
  Beat This! (two outputs), and a GPU run compared with the processor. The last two need
  `SIMPLE_ONNX_TEST_BEAT_MODEL` and (GPU) `SIMPLE_ONNX_TRT_RTX_DIR`; they print SKIPPED without.

### Changed
- `ONNX_SESSION.load` keeps ONNX Runtime's own message in `last_error` when it fails (it was
  swallowed) and applies the new session settings. It behaves as before for callers that set
  none. Its postcondition now also says `is_loaded` implies no `last_error`, and not loaded
  implies one.
- `ONNX_PROVIDER.requires_gpu` is True for `NvTensorRT*` names.

## [1.2.0] - 2026-11-26

### Changed
- ONNX Runtime 1.17.3 to **1.32.0** (Microsoft's NuGet package, signed), headers, import
  library and DLLs. Suite 19/0; simple_image_ai's cutout masks still match rembg's (6/0);
  simple_speech's sherpa-onnx diarization runs on the same DLL (18/0).

### Fixed
- Every test run before today loaded Windows' own `System32\onnxruntime.dll` (1.17.1), not
  ours: Windows searches System32 before PATH. `ec.sh run` now copies it beside the test exe.
- An onnxruntime.dll without this build's API crashed `SIMPLE_ONNX.make` (it created the
  environment through a null API pointer). New `ONNX_ENVIRONMENT.is_ready`; no environment is
  created without the API, and `ONNX_SESSION.load` then leaves `is_loaded` False. Against
  Windows' copy the suite now reports 2 clean failures instead of 13 crashes.

## [1.1.0] - 2026-10-11

### Fixed
- Tensor input is staged in C memory (`to_ort_value`), so a collection can no longer move
  data ONNX Runtime is still reading (G9, merged earlier today, recorded here).
- Session creation and both inference calls are marked `C blocking`. A collection waits for
  every thread inside an unmarked C call, so a long load or run froze every other processor
  with it: simple_prompter's window stopped for 5 seconds while BiRefNet-portrait loaded and
  10 while it ran. Measured with simple_image_ai's `test_cutout_lets_other_processors_run`:
  the longest stall on the other processor fell from 12,785 ms to under 650 ms. Safe because
  every argument is C memory (C_STRING, MANAGED_POINTER, input staged by `to_ort_value`).

## [1.0.0] - 2026-01-31

### Added
- **Core Library Features:**
  - SIMPLE_ONNX facade for ONNX Runtime access
  - ONNX_TENSOR with support for multiple data types (float32, int32, int64, bool, float16)
  - ONNX_SESSION with configurable execution providers and optimization levels
  - ONNX_MODEL for model metadata inspection
  - ONNX_SHAPE for tensor dimension handling
  - ONNX_RESULT with XOR pattern (success OR failure, never both)

- **Type Safety & Verification:**
  - Design by Contract throughout (91+ contract clauses)
  - Void-safe implementation (void_safety="all")
  - Type-specific tensor creation (make_float32, make_int32, etc.)
  - Contract-verified shape compatibility checking

- **Execution Providers:**
  - CPU (default)
  - CUDA support
  - TensorRT support
  - CoreML support
  - Provider availability checking and selection

- **Performance Optimization:**
  - Graph optimization levels (0-3)
  - Session reuse for batch processing
  - Provider selection for GPU acceleration
  - Inline C externals for direct ONNX Runtime C API access

- **Integration:**
  - SCOOP compatible (concurrent/parallel safe)
  - Integrated with simple_speech library
  - 14+ passing tests (100% pass rate)

### Technical Details
- **Language:** Eiffel
- **Compiler:** EiffelStudio 25.02+
- **Dependencies:** ONNX Runtime C library only (no Python)
- **Architecture:** Facade pattern with immutable tensor design
- **Concurrency:** SCOOP-compatible for parallel use
- **Memory:** Eiffel GC + C library resource management

### Documentation
- Comprehensive GitHub Pages documentation site
- Quick API reference with common patterns
- User guide with workflow examples
- Full API reference for all classes
- Architecture documentation with design decisions
- Cookbook with 8 real-world recipes

### Testing
- 14+ integration tests
- Simple_speech integration validation
- ONNX foundation tests
- 100% test pass rate

### Build & Release
- Professional documentation site (/docs)
- MIT License
- Production-ready binaries
- Clean ECF configuration

## Installation

```bash
# Add to your ECF configuration:
<library name="simple_onnx" location="$SIMPLE_EIFFEL/simple_onnx/simple_onnx.ecf"/>

# Ensure ONNX Runtime C library is available:
# - Windows: onnxruntime.dll in PATH
# - Linux: libonnxruntime.so in LD_LIBRARY_PATH
# - macOS: libonnxruntime.dylib in DYLD_LIBRARY_PATH
```

## Status

✅ **Production Ready**

- Compiles successfully with zero warnings
- All tests passing
- Integrated with simple_speech
- Ready for deployment

## License

MIT License

Copyright (c) 2026 Simple Eiffel Contributors

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT.

## Support

- **Documentation:** https://simple-eiffel.github.io/simple_onnx/
- **GitHub:** https://github.com/simple-eiffel/simple_onnx
- **Issues:** https://github.com/simple-eiffel/simple_onnx/issues
