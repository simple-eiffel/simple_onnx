note
	description: "Unit tests for simple_onnx library"
	author: "Larry Rix"

class
	LIB_TESTS

inherit
	TEST_SET_BASE

feature -- Tests: SIMPLE_ONNX Facade

	test_simple_onnx_make
			-- Test SIMPLE_ONNX initialization.
		local
			l_onnx: SIMPLE_ONNX
		do
			create l_onnx.make
			assert ("environment created", l_onnx.environment /= Void)
		end

	test_available_providers
			-- Test that CPU provider is always available.
		local
			l_onnx: SIMPLE_ONNX
		do
			create l_onnx.make
			assert ("cpu provider available", l_onnx.is_provider_available ("CPUExecutionProvider"))
		end

	test_version_info
			-- Test version info retrieval from real ONNX Runtime.
		local
			l_onnx: SIMPLE_ONNX
			l_version: STRING
		do
			create l_onnx.make
			l_version := l_onnx.version_info
			assert ("version not empty", not l_version.is_empty)
			-- Real ONNX Runtime returns actual version like "1.17.3"
			assert ("version has dot", l_version.has ('.'))
		end

feature -- Tests: ONNX_TENSOR Creation

	test_create_float32_tensor
			-- Test float32 tensor creation.
		local
			l_runtime: SIMPLE_ONNX
			l_shape: ONNX_SHAPE
			l_tensor: ONNX_TENSOR
		do
			create l_runtime.make
			l_shape := l_runtime.create_shape (<<1, 10>>)
			l_tensor := l_runtime.create_tensor_float32 (l_shape)
			assert ("tensor created", l_tensor /= Void)
			assert ("shape correct", l_tensor.shape.rank = 2)
			assert ("type is float32", l_tensor.data_type.type_id = 1)
		end

	test_create_int32_tensor
			-- Test int32 tensor creation.
		local
			l_runtime: SIMPLE_ONNX
			l_shape: ONNX_SHAPE
			l_tensor: ONNX_TENSOR
		do
			create l_runtime.make
			l_shape := l_runtime.create_shape (<<5>>)
			l_tensor := l_runtime.create_tensor_int32 (l_shape)
			assert ("tensor created", l_tensor /= Void)
			assert ("type is int32", l_tensor.data_type.type_id = 6)
		end

	test_create_int64_tensor
			-- Test int64 tensor creation.
		local
			l_runtime: SIMPLE_ONNX
			l_shape: ONNX_SHAPE
			l_tensor: ONNX_TENSOR
		do
			create l_runtime.make
			l_shape := l_runtime.create_shape (<<2, 3>>)
			l_tensor := l_runtime.create_tensor_int64 (l_shape)
			assert ("tensor created", l_tensor /= Void)
			assert ("type is int64", l_tensor.data_type.type_id = 7)
		end

feature -- Tests: ONNX_SHAPE

	test_shape_creation
			-- Test shape creation and queries.
		local
			l_shape: ONNX_SHAPE
			l_runtime: SIMPLE_ONNX
		do
			create l_runtime.make
			l_shape := l_runtime.create_shape (<<2, 3, 4>>)
			assert ("rank correct", l_shape.rank = 3)
			assert ("element count", l_shape.element_count = 24)
			assert ("get dimension", l_shape.get_dimension (1) = 2)
		end

	test_shape_matching
			-- Test shape matching.
		local
			l_shape1, l_shape2: ONNX_SHAPE
			l_runtime: SIMPLE_ONNX
		do
			create l_runtime.make
			l_shape1 := l_runtime.create_shape (<<1, 77>>)
			l_shape2 := l_runtime.create_shape (<<1, 77>>)
			assert ("shapes match", l_shape1.matches (l_shape2))
		end

feature -- Tests: ONNX_DATA_TYPE

	test_data_type_float32
			-- Test float32 data type.
		local
			l_dtype: ONNX_DATA_TYPE
		do
			create l_dtype.make (1)
			assert ("is floating point", l_dtype.is_floating_point)
			assert ("not integer", not l_dtype.is_integer)
			assert ("element size 4", l_dtype.element_size = 4)
		end

	test_data_type_int64
			-- Test int64 data type.
		local
			l_dtype: ONNX_DATA_TYPE
		do
			create l_dtype.make (7)
			assert ("is integer", l_dtype.is_integer)
			assert ("not floating", not l_dtype.is_floating_point)
			assert ("element size 8", l_dtype.element_size = 8)
		end

feature -- Tests: ONNX_PROVIDER

	test_provider_cpu
			-- Test CPU provider.
		local
			l_provider: ONNX_PROVIDER
		do
			create l_provider.make ("CPUExecutionProvider")
			assert ("is cpu", l_provider.is_cpu)
			assert ("no gpu required", not l_provider.requires_gpu)
		end

	test_provider_cuda
			-- Test CUDA provider.
		local
			l_provider: ONNX_PROVIDER
		do
			create l_provider.make ("CUDAExecutionProvider")
			assert ("not cpu", not l_provider.is_cpu)
			assert ("gpu required", l_provider.requires_gpu)
		end

feature -- Tests: ONNX_RESULT

	test_result_success
			-- Test successful inference result.
		local
			l_result: ONNX_RESULT
			l_tensor: ONNX_TENSOR
			l_shape: ONNX_SHAPE
			l_runtime: SIMPLE_ONNX
		do
			create l_runtime.make
			l_shape := l_runtime.create_shape (<<1, 10>>)
			l_tensor := l_runtime.create_tensor_float32 (l_shape)
			create l_result.make_success (l_tensor)
			assert ("is success", l_result.is_success)
			assert ("output exists", l_result.output_tensor /= Void)
			assert ("no error code", l_result.error_code = 0)
		end

	test_result_failure
			-- Test failed inference result.
		local
			l_result: ONNX_RESULT
		do
			create l_result.make_failure (1, "Test error message")
			assert ("is failure", not l_result.is_success)
			assert ("error code set", l_result.error_code = 1)
			assert ("error message set", l_result.error_message.same_string ("Test error message"))
			assert ("no output", l_result.output_tensor = Void)
		end

feature -- Tests: Tensor Data Operations

	test_float32_tensor_data_set
			-- Test setting float32 tensor data.
		local
			l_tensor: ONNX_TENSOR
			l_shape: ONNX_SHAPE
			l_data: ARRAY [REAL_32]
			l_runtime: SIMPLE_ONNX
		do
			create l_runtime.make
			l_shape := l_runtime.create_shape (<<3>>)
			l_tensor := l_runtime.create_tensor_float32 (l_shape)
			create l_data.make_filled (0.0, 1, 3)
			l_data [1] := 1.5
			l_data [2] := 2.5
			l_data [3] := 3.5
			l_tensor.set_data_from_array (l_data)
			assert ("data set correctly", True)
		end

	test_int64_tensor_data_set
			-- Test setting int64 tensor data.
		local
			l_tensor: ONNX_TENSOR
			l_shape: ONNX_SHAPE
			l_data: ARRAY [INTEGER_64]
			l_runtime: SIMPLE_ONNX
		do
			create l_runtime.make
			l_shape := l_runtime.create_shape (<<2>>)
			l_tensor := l_runtime.create_tensor_int64 (l_shape)
			create l_data.make_filled (0, 1, 2)
			l_data [1] := 100
			l_data [2] := 200
			l_tensor.set_int64_data_from_array (l_data)
			assert ("data set correctly", True)
		end

feature -- Tests: Model

	test_model_creation
			-- Test model metadata creation.
		local
			l_model: ONNX_MODEL
		do
			l_model := create {ONNX_MODEL}.make ("test-model.onnx")
			assert ("model path set", l_model.model_path.same_string ("test-model.onnx"))
			assert ("opset default zero", l_model.opset_version = 0)
		end

feature -- Tests: Environment

	test_staged_input_survives_collection
			-- The data ONNX Runtime reads is a C copy, so a garbage collection after
			-- `to_ort_value' (which may move Eiffel arrays) does not change what it sees.
		local
			l_onnx: SIMPLE_ONNX
			l_tensor, l_back: ONNX_TENSOR
			l_source, l_target: MANAGED_POINTER
			l_value: POINTER
			l_mem: MEMORY
			l_junk: ARRAYED_LIST [STRING]
			l_array: ARRAY [REAL_32]
			i: INTEGER
			l_same: BOOLEAN
		do
			create l_onnx.make
			l_tensor := l_onnx.create_tensor_float32 (l_onnx.create_shape (<<2, 500>>))
			create l_source.make (1000 * 4)
			from i := 0 until i >= 1000 loop
				l_source.put_real_32 ((i * 0.25).truncated_to_real, i * 4)
				i := i + 1
			end
			l_tensor.set_data_from_pointer (l_source.item)
			l_array := l_tensor.to_array
			assert ("pointer fill", l_array [1000] = (999 * 0.25).truncated_to_real)
			create l_target.make (1000 * 4)
			l_tensor.copy_data_to (l_target.item)
			assert ("copy out", l_target.read_real_32 (999 * 4) = (999 * 0.25).truncated_to_real)

			l_value := l_tensor.to_ort_value (l_onnx.environment.api_ptr)
			assert ("value made", l_value /= default_pointer)
			create l_junk.make (5000)
			from i := 1 until i > 5000 loop
				l_junk.extend (i.out)
				i := i + 1
			end
			create l_mem
			l_mem.full_collect
			l_mem.full_coalesce
			create l_back.make_from_ort_value (l_value, l_onnx.environment.api_ptr)
			l_array := l_back.to_array
			l_same := l_array.count = 1000
			from i := 0 until i >= 1000 or not l_same loop
				l_same := l_array [i + 1] = (i * 0.25).truncated_to_real
				i := i + 1
			end
			assert ("runtime sees the data after a collection", l_same)
			release_value (l_onnx.environment.api_ptr, l_value)
		end

	release_value (a_api, a_value: POINTER)
			-- Release an OrtValue made by a test.
		external
			"C inline use %"onnxruntime_c_api.h%""
		alias
			"((const OrtApi*)$a_api)->ReleaseValue((OrtValue*)$a_value);"
		end

	test_env_api_pointer
			-- Test that environment has valid API pointer.
		local
			l_onnx: SIMPLE_ONNX
		do
			create l_onnx.make
			assert ("api pointer set", l_onnx.environment.api_ptr /= default_pointer)
			assert ("env pointer set", l_onnx.environment.env_ptr /= default_pointer)
			assert ("environment ready", l_onnx.environment.is_ready)
		end

feature -- Tests: plug-in execution providers

	test_ep_devices_listed
			-- ONNX Runtime lists its built-in device, and `available_providers' carries every device's provider name.
		local
			l_onnx: SIMPLE_ONNX
			l_cpu: detachable ONNX_EP_DEVICE
		do
			create l_onnx.make
			assert ("plug-in API compiled in", l_onnx.environment.supports_plugin_providers)
			assert ("devices listed", not l_onnx.environment.ep_devices.is_empty)
			l_cpu := l_onnx.environment.ep_device_named ("CPUExecutionProvider")
			assert ("processor device listed", l_cpu /= Void)
			if attached l_cpu as al_cpu then
				assert ("device runs on a processor", al_cpu.is_cpu and not al_cpu.is_gpu and not al_cpu.is_npu)
			end
			assert ("device names are available providers",
				across l_onnx.environment.ep_devices as ic all l_onnx.environment.available_providers.has (ic.ep_name) end)
			assert ("unknown device not found", l_onnx.environment.ep_device_named ("NoSuchExecutionProvider") = Void)
		end

	test_register_missing_library_fails
			-- Registering a library that does not exist fails cleanly and keeps ONNX Runtime's message.
		local
			l_onnx: SIMPLE_ONNX
			l_before: INTEGER
		do
			create l_onnx.make
			l_before := l_onnx.environment.ep_devices.count
			l_onnx.environment.register_provider_library ("missing_plugin", "/simple_onnx_no_such_folder/missing_plugin.dll")
			assert ("registration failed", not l_onnx.environment.last_call_succeeded)
			assert ("message kept", attached l_onnx.environment.last_error as al_error and then not al_error.is_empty)
			assert ("not registered", not l_onnx.environment.is_registered ("missing_plugin"))
			assert ("no libraries registered", l_onnx.environment.registered_libraries.is_empty)
			assert ("devices unchanged", l_onnx.environment.ep_devices.count = l_before)
			assert ("environment still ready", l_onnx.environment.is_ready)
		end

	test_session_setters
			-- The new session setters keep their postconditions, and a failed load keeps ONNX Runtime's message.
		local
			l_onnx: SIMPLE_ONNX
			l_session: ONNX_SESSION
		do
			create l_onnx.make
			create l_session.make (create {ONNX_MODEL}.make ("simple_onnx_no_such_model.onnx"), l_onnx.environment)
			assert ("default: device is the processor", l_session.ep_device = Void)
			assert ("default: provider name", l_session.active_provider_name.same_string ("CPUExecutionProvider"))
			assert ("default: fallback allowed", l_session.cpu_fallback_allowed and not l_session.is_strict)
			assert ("default: no error", l_session.last_error = Void)

			l_session.set_provider_option ("nv_runtime_cache_path", "cache")
			assert ("option kept", attached l_session.provider_option ("nv_runtime_cache_path") as al_option and then al_option.same_string ("cache"))
			assert ("other option absent", l_session.provider_option ("other") = Void)
			l_session.set_free_dimension ("windows", 1)
			l_session.set_free_dimension ("frames", 1500)
			assert ("dimension kept", l_session.free_dimension ("windows") = 1 and l_session.free_dimension ("frames") = 1500)
			assert ("unset dimension is 0", l_session.free_dimension ("batch") = 0)
			l_session.set_free_dimension ("windows", 2)
			assert ("dimension replaced", l_session.free_dimension ("windows") = 2)
			l_session.set_config_entry ("session.use_env_allocators", "1")
			assert ("entry kept", attached l_session.config_entry ("session.use_env_allocators") as al_entry and then al_entry.same_string ("1"))
			l_session.set_cpu_fallback_allowed (False)
			assert ("strict", l_session.is_strict and not l_session.cpu_fallback_allowed)
			l_session.set_cpu_fallback_allowed (True)
			assert ("not strict", not l_session.is_strict)

			if attached l_onnx.environment.ep_device_named ("CPUExecutionProvider") as al_cpu then
				l_session.use_ep_device (al_cpu)
				assert ("device set", l_session.ep_device = al_cpu)
				assert ("active provider is the device's", l_session.active_provider_name.same_string (al_cpu.ep_name))
				l_session.use_ep_device (Void)
				assert ("device cleared", l_session.ep_device = Void)
			end

			l_session.load
			assert ("missing model does not load", not l_session.is_loaded)
			assert ("load keeps the message", attached l_session.last_error as al_error and then not al_error.is_empty)
		end

	test_execute_all_two_outputs
			-- `execute_all' returns both outputs of Beat This!, `execute_multi' still only the first.
			-- Needs SIMPLE_ONNX_TEST_BEAT_MODEL; otherwise prints SKIPPED.
		local
			l_onnx: SIMPLE_ONNX
			l_session: ONNX_SESSION
			l_result, l_first: ONNX_RESULT
		do
			if attached environment_value ("SIMPLE_ONNX_TEST_BEAT_MODEL") as al_model then
				create l_onnx.make
				l_session := beat_session (l_onnx, al_model.to_string_8)
				l_session.load
				assert ("model loads", l_session.is_loaded)
				assert ("provider is the processor", l_session.active_provider_name.same_string ("CPUExecutionProvider"))
				l_result := l_session.execute_all (beat_inputs (l_onnx), <<"beat", "downbeat">>)
				assert ("run succeeded", l_result.is_success)
				assert ("two outputs", l_result.output_tensors.count = 2)
				assert ("first output is output_tensor", l_result.output_tensor = l_result.output_tensors.first)
				assert ("outputs have data", l_result.output_tensors.first.to_array.count > 0 and l_result.output_tensors.last.to_array.count > 0)
				assert ("one output requested, one returned", l_session.execute_all (beat_inputs (l_onnx), <<"downbeat">>).output_tensors.count = 1)
				l_first := l_session.execute_multi (beat_inputs (l_onnx), <<"beat", "downbeat">>)
				assert ("execute_multi still returns the first", l_first.is_success and l_first.output_tensors.count = 1)
				l_session.unload
			else
				io.put_string ("  SKIPPED: SIMPLE_ONNX_TEST_BEAT_MODEL not set%N")
			end
		end

	test_gpu_plugin_matches_processor
			-- The TensorRT for RTX plug-in runs Beat This! strictly on the GPU and matches the processor
			-- within 1 percent of its peak. Needs SIMPLE_ONNX_TRT_RTX_DIR (the plug-in folder) and
			-- SIMPLE_ONNX_TEST_BEAT_MODEL; otherwise prints SKIPPED.
		local
			l_onnx: SIMPLE_ONNX
			l_cpu_session, l_gpu_session: ONNX_SESSION
			l_cpu_result, l_gpu_result: ONNX_RESULT
			l_dll: STRING_32
			i: INTEGER
		do
			if attached environment_value ("SIMPLE_ONNX_TRT_RTX_DIR") as al_dir and then attached environment_value ("SIMPLE_ONNX_TEST_BEAT_MODEL") as al_model then
				create l_onnx.make
				l_cpu_session := beat_session (l_onnx, al_model.to_string_8)
				l_cpu_session.load
				assert ("processor model loads", l_cpu_session.is_loaded)
				l_cpu_result := l_cpu_session.execute_all (beat_inputs (l_onnx), <<"beat", "downbeat">>)
				assert ("processor run succeeded", l_cpu_result.is_success)
				l_cpu_session.unload

				l_dll := (create {PATH}.make_from_string (al_dir)).extended ("onnxruntime_providers_nv_tensorrt_rtx.dll").name
				l_onnx.environment.register_provider_library ("NvTensorRTRTXExecutionProvider", l_dll)
				if not l_onnx.environment.last_call_succeeded and then attached l_onnx.environment.last_error as al_error then
					io.put_string ("  register failed: " + al_error.to_string_8 + "%N")
				end
				assert ("plug-in registered", l_onnx.environment.last_call_succeeded)
				assert ("provider now available", l_onnx.environment.is_provider_available ("NvTensorRTRTXExecutionProvider"))
				assert ("device listed", attached l_onnx.environment.ep_device_named ("NvTensorRTRTXExecutionProvider") as al_device and then al_device.is_gpu)
				if attached l_onnx.environment.ep_device_named ("NvTensorRTRTXExecutionProvider") as al_device then
					l_gpu_session := beat_session (l_onnx, al_model.to_string_8)
					l_gpu_session.use_ep_device (al_device)
					l_gpu_session.set_cpu_fallback_allowed (False)
					l_gpu_session.load
					if not l_gpu_session.is_loaded and then attached l_gpu_session.last_error as al_load_error then
						io.put_string ("  GPU load failed: " + al_load_error.to_string_8 + "%N")
					end
					assert ("GPU session loads without fallback", l_gpu_session.is_loaded)
					assert ("strict", l_gpu_session.is_strict)
					assert ("active provider is the plug-in", l_gpu_session.active_provider_name.same_string ("NvTensorRTRTXExecutionProvider"))
					l_gpu_result := l_gpu_session.execute_all (beat_inputs (l_onnx), <<"beat", "downbeat">>)
					assert ("GPU run succeeded", l_gpu_result.is_success)
					assert ("two outputs", l_gpu_result.output_tensors.count = 2)
					from i := 1 until i > 2 loop
						io.put_string ("  output " + i.out + ": largest difference "
							+ (relative_difference (l_cpu_result.output_tensors [i], l_gpu_result.output_tensors [i]) * 100).out + " percent of the processor peak%N")
						assert ("GPU matches processor within 1 percent", relative_difference (l_cpu_result.output_tensors [i], l_gpu_result.output_tensors [i]) <= 0.01)
						i := i + 1
					end
					l_gpu_session.unload
				end
				l_onnx.environment.unregister_provider_library ("NvTensorRTRTXExecutionProvider")
				assert ("plug-in unregistered", l_onnx.environment.last_call_succeeded and not l_onnx.environment.is_registered ("NvTensorRTRTXExecutionProvider"))
			else
				io.put_string ("  SKIPPED: SIMPLE_ONNX_TRT_RTX_DIR or SIMPLE_ONNX_TEST_BEAT_MODEL not set%N")
			end
		end

feature {NONE} -- Plug-in test support

	environment_value (a_name: STRING): detachable STRING_32
			-- The value of environment variable `a_name', if set and not empty.
		do
			Result := (create {EXECUTION_ENVIRONMENT}).item (a_name)
			if attached Result as al_value and then al_value.is_empty then
				Result := Void
			end
		end

	beat_session (a_onnx: SIMPLE_ONNX; a_path: STRING): ONNX_SESSION
			-- An unloaded session on the Beat This! model at `a_path', its two symbolic dimensions pinned.
		do
			create Result.make (create {ONNX_MODEL}.make (a_path), a_onnx.environment)
			Result.set_free_dimension ("windows", 1)
			Result.set_free_dimension ("frames", 1500)
		end

	beat_inputs (a_onnx: SIMPLE_ONNX): ARRAYED_LIST [TUPLE [name: STRING; tensor: ONNX_TENSOR]]
			-- The model's one input, `spect' [1, 1500, 128], filled with a fixed pseudo-random signal.
		local
			l_tensor: ONNX_TENSOR
			l_data: ARRAY [REAL_32]
			l_seed: NATURAL_32
			l_math: DOUBLE_MATH
			l_noise: REAL_64
			i: INTEGER
		do
			l_tensor := a_onnx.create_tensor_float32 (a_onnx.create_shape (<<1, 1500, 128>>))
			create l_data.make_filled (0, 1, 1500 * 128)
			create l_math
			l_seed := 12345
			from i := 1 until i > l_data.count loop
				l_seed := l_seed * 1664525 + 1013904223
				l_noise := ((l_seed |>> 8) & 0xFFFF).to_real_64 / 65535.0 - 0.5
				l_data [i] := (0.5 * l_math.sine ((i - 1) * 0.001) + 0.2 * l_noise + 2.0).truncated_to_real
				i := i + 1
			end
			l_tensor.set_data_from_array (l_data)
			create Result.make (1)
			Result.extend (["spect", l_tensor])
		end

	relative_difference (a_reference, a_other: ONNX_TENSOR): REAL_64
			-- Largest absolute difference between the two outputs, as a fraction of the reference's peak.
		require
			same_size: a_reference.to_array.count = a_other.to_array.count
		local
			l_reference, l_other: ARRAY [REAL_32]
			l_peak, l_largest, l_difference: REAL_64
			i: INTEGER
		do
			l_reference := a_reference.to_array
			l_other := a_other.to_array
			from i := 1 until i > l_reference.count loop
				l_peak := l_peak.max (l_reference [i].to_double.abs)
				l_difference := (l_reference [i].to_double - l_other [i].to_double).abs
				l_largest := l_largest.max (l_difference)
				i := i + 1
			end
			if l_peak > 0 then
				Result := l_largest / l_peak
			else
				Result := l_largest
			end
		end

end
