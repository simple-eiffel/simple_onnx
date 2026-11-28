note
	description: "ONNX inference session (model-specific)"
	author: "Larry Rix"

class
	ONNX_SESSION

create
	make

feature {NONE} -- Initialization

	make (a_model: ONNX_MODEL; a_env: ONNX_ENVIRONMENT)
			-- Create session for `a_model` using environment `a_env`.
		require
			model_not_void: a_model /= Void
			env_not_void: a_env /= Void
		do
			model := a_model
			environment := a_env
			provider := create {ONNX_PROVIDER}.make ("CPUExecutionProvider")
			optimization_level := 2
			is_loaded := False
			session_ptr := default_pointer
			create provider_options.make (4)
			create free_dimensions.make (4)
			create config_entries.make (4)
			cpu_fallback_allowed := True
		ensure
			model_set: model = a_model
			env_set: environment = a_env
			default_provider: provider.name.same_string ("CPUExecutionProvider")
			default_optimization: optimization_level = 2
		end

feature -- Access

	model: ONNX_MODEL
			-- Associated model.

	environment: ONNX_ENVIRONMENT
			-- ONNX Runtime environment.

	provider: ONNX_PROVIDER
			-- Execution provider (CPU, CUDA, TensorRT, etc.).

	optimization_level: INTEGER
			-- Optimization level (0=disabled, 1=basic, 2=extended, 99=all).

	is_loaded: BOOLEAN
			-- Is the session currently loaded and ready for inference?

	session_ptr: POINTER
			-- Native ONNX session pointer (OrtSession*).

	ep_device: detachable ONNX_EP_DEVICE
			-- The plug-in (or listed) device the session will run on; Void means the processor,
			-- the default.

	active_provider_name: STRING
			-- Name of the execution provider the session runs on: the device's `ep_name' when
			-- `use_ep_device' chose one, else "CPUExecutionProvider". Definitive after `load'.
		do
			if attached ep_device as al_device then
				Result := al_device.ep_name.twin
			else
				Result := "CPUExecutionProvider"
			end
		ensure
			result_not_empty: not Result.is_empty
		end

	is_strict: BOOLEAN
			-- Must every node run on the chosen provider (no processor fallback)?
		do
			Result := not cpu_fallback_allowed
		ensure
			definition: Result = not cpu_fallback_allowed
		end

	cpu_fallback_allowed: BOOLEAN
			-- May ONNX Runtime run nodes the chosen provider cannot take on the processor?
			-- True by default.

	last_error: detachable STRING_32
			-- ONNX Runtime's own message when the last `load' failed; Void otherwise.

	provider_option (a_key: STRING): detachable STRING
			-- The value set for provider option `a_key', if any.
		require
			key_not_empty: not a_key.is_empty
		do
			Result := provider_options.item (a_key)
		end

	free_dimension (a_name: STRING): INTEGER_64
			-- The value set for symbolic input dimension `a_name'; 0 when none.
		require
			name_not_empty: not a_name.is_empty
		do
			Result := free_dimensions.item (a_name)
		ensure
			non_negative: Result >= 0
		end

	config_entry (a_key: STRING): detachable STRING
			-- The value set for session configuration entry `a_key', if any.
		require
			key_not_empty: not a_key.is_empty
		do
			Result := config_entries.item (a_key)
		end

feature -- Configuration

	set_provider (a_provider: STRING)
			-- Set execution provider.
		require
			provider_not_void: a_provider /= Void
			provider_not_empty: not a_provider.is_empty
			not_loaded: not is_loaded
		do
			provider := create {ONNX_PROVIDER}.make (a_provider)
		ensure
			provider_set: provider.name.same_string (a_provider)
		end

	set_optimization_level (a_level: INTEGER)
			-- Set graph optimization level.
		require
			valid_level: a_level >= 0 and a_level <= 99
			not_loaded: not is_loaded
		do
			optimization_level := a_level
		ensure
			level_set: optimization_level = a_level
		end

feature -- Configuration: plug-in providers

	use_ep_device (a_device: detachable ONNX_EP_DEVICE)
			-- Run the session on `a_device' (from `{ONNX_ENVIRONMENT}.ep_devices').
			-- Void means the processor, the default.
		require
			not_loaded: not is_loaded
		do
			ep_device := a_device
		ensure
			device_set: ep_device = a_device
		end

	set_provider_option (a_key, a_value: STRING)
			-- Pass option `a_key' = `a_value' to the provider chosen by `use_ep_device'
			-- (for example "nv_runtime_cache_path"). Applies only when a device is set.
		require
			not_loaded: not is_loaded
			key_not_empty: not a_key.is_empty
		do
			provider_options.force (a_value.twin, a_key.twin)
		ensure
			option_set: attached provider_option (a_key) as al_value and then al_value.same_string (a_value)
		end

	set_free_dimension (a_name: STRING; a_value: INTEGER_64)
			-- Pin the symbolic input dimension `a_name' to `a_value'. A plug-in engine build
			-- fails without a value for every symbolic dimension.
		require
			not_loaded: not is_loaded
			name_not_empty: not a_name.is_empty
			value_positive: a_value > 0
		do
			free_dimensions.force (a_value, a_name.twin)
		ensure
			dimension_set: free_dimension (a_name) = a_value
		end

	set_config_entry (a_key, a_value: STRING)
			-- Set the session configuration entry `a_key' to `a_value' (ONNX Runtime's
			-- AddSessionConfigEntry).
		require
			not_loaded: not is_loaded
			key_not_empty: not a_key.is_empty
		do
			config_entries.force (a_value.twin, a_key.twin)
		ensure
			entry_set: attached config_entry (a_key) as al_value and then al_value.same_string (a_value)
		end

	set_cpu_fallback_allowed (a_allowed: BOOLEAN)
			-- Allow (the default) or forbid running nodes on the processor that the chosen
			-- provider cannot take. False writes the entry "session.disable_cpu_ep_fallback=1"
			-- at `load', so a session that cannot run wholly on the device fails to load.
		require
			not_loaded: not is_loaded
		do
			cpu_fallback_allowed := a_allowed
		ensure
			allowed_set: cpu_fallback_allowed = a_allowed
			strict_is_opposite: is_strict = not a_allowed
		end

feature -- Lifecycle

	load
			-- Load model into memory and prepare for inference.
		require
			not_already_loaded: not is_loaded
			model_path_set: model.model_path /= Void
		local
			l_c_path: C_STRING
			l_keep: ARRAYED_LIST [C_STRING]
			l_provider_keys, l_provider_values, l_config_keys, l_config_values, l_dimension_names: ARRAYED_LIST [STRING]
			l_dimension_values: MANAGED_POINTER
			l_key_ptrs, l_value_ptrs, l_config_key_ptrs, l_config_value_ptrs, l_dimension_name_ptrs: MANAGED_POINTER
			l_error: ONNX_ERROR_BUFFER
			l_device: POINTER
			i: INTEGER
		do
			last_error := Void
			if environment.is_ready then
				create l_keep.make (16)
				create l_c_path.make (model.model_path)
				create l_error.make
				if attached ep_device as al_device then
					l_device := al_device.handle
				end
				create l_provider_keys.make (provider_options.count)
				create l_provider_values.make (provider_options.count)
				if l_device /= default_pointer then
					from provider_options.start until provider_options.after loop
						l_provider_keys.extend (provider_options.key_for_iteration)
						l_provider_values.extend (provider_options.item_for_iteration)
						provider_options.forth
					end
				end
				create l_config_keys.make (config_entries.count + 1)
				create l_config_values.make (config_entries.count + 1)
				from config_entries.start until config_entries.after loop
					l_config_keys.extend (config_entries.key_for_iteration)
					l_config_values.extend (config_entries.item_for_iteration)
					config_entries.forth
				end
				if not cpu_fallback_allowed then
					l_config_keys.extend ("session.disable_cpu_ep_fallback")
					l_config_values.extend ("1")
				end
				create l_dimension_names.make (free_dimensions.count)
				create l_dimension_values.make (free_dimensions.count.max (1) * 8)
				i := 0
				from free_dimensions.start until free_dimensions.after loop
					l_dimension_names.extend (free_dimensions.key_for_iteration)
					l_dimension_values.put_integer_64 (free_dimensions.item_for_iteration, i * 8)
					i := i + 1
					free_dimensions.forth
				end
				l_key_ptrs := pointer_array (l_provider_keys, l_keep)
				l_value_ptrs := pointer_array (l_provider_values, l_keep)
				l_config_key_ptrs := pointer_array (l_config_keys, l_keep)
				l_config_value_ptrs := pointer_array (l_config_values, l_keep)
				l_dimension_name_ptrs := pointer_array (l_dimension_names, l_keep)
				session_ptr := c_create_session (environment.api_ptr, environment.env_ptr,
					l_c_path.item, optimization_level, l_device,
					l_key_ptrs.item, l_value_ptrs.item, l_provider_keys.count,
					l_dimension_name_ptrs.item, l_dimension_values.item, l_dimension_names.count,
					l_config_key_ptrs.item, l_config_value_ptrs.item, l_config_keys.count,
					l_error.item, l_error.capacity)
				if session_ptr = default_pointer then
					if l_error.is_empty then
						last_error := "ONNX Runtime could not create the session"
					else
						last_error := l_error.text
					end
				end
			else
				last_error := "ONNX Runtime API is not available (an older onnxruntime.dll was loaded)"
			end
			is_loaded := (session_ptr /= default_pointer)
			if is_loaded then
				model.populate_from_session (session_ptr, environment.api_ptr)
			end
		ensure
			loaded: is_loaded implies session_ptr /= default_pointer
			error_when_not_loaded: (not is_loaded) implies last_error /= Void
			no_error_when_loaded: is_loaded implies last_error = Void
		end

	unload
			-- Unload model and free session.
		require
			is_loaded: is_loaded
		do
			c_release_session (environment.api_ptr, session_ptr)
			session_ptr := default_pointer
			is_loaded := False
		ensure
			not_loaded: not is_loaded
		end

feature -- Inference: Single Input

	execute (a_input: ONNX_TENSOR): ONNX_RESULT
			-- Execute inference with single input `a_input`.
		require
			session_loaded: is_loaded
			input_not_void: a_input /= Void
		local
			l_input_value: POINTER
			l_output_value: POINTER
			l_input_name: detachable STRING
			l_output_name: detachable STRING
			l_c_input_name: C_STRING
			l_c_output_name: C_STRING
			l_output_tensor: ONNX_TENSOR
		do
			l_input_name := model.input_name (0)
			l_output_name := model.output_name (0)
			if l_input_name = Void then
				l_input_name := "input"
			end
			if l_output_name = Void then
				l_output_name := "output"
			end
			create l_c_input_name.make (l_input_name)
			create l_c_output_name.make (l_output_name)

			l_input_value := a_input.to_ort_value (environment.api_ptr)
			if l_input_value = default_pointer then
				create Result.make_failure (1, "Failed to create input OrtValue")
			else
				l_output_value := c_run_single (environment.api_ptr, session_ptr,
					l_c_input_name.item, l_input_value, l_c_output_name.item)

				if l_output_value /= default_pointer then
					create l_output_tensor.make_from_ort_value (l_output_value, environment.api_ptr)
					create Result.make_success (l_output_tensor)
					c_release_value (environment.api_ptr, l_output_value)
				else
					create Result.make_failure (2, "ONNX inference failed to produce output")
				end
				c_release_value (environment.api_ptr, l_input_value)
			end
		ensure
			result_not_void: Result /= Void
			success_has_output: Result.is_success implies Result.output_tensor /= Void
			failure_has_error: (not Result.is_success) implies Result.error_code /= 0
		end

feature -- Inference: Multi-Input

	execute_multi (a_inputs: ARRAYED_LIST [TUPLE [name: STRING; tensor: ONNX_TENSOR]];
			a_output_names: ARRAYED_LIST [STRING]): ONNX_RESULT
			-- Execute inference with multiple named inputs.
		require
			session_loaded: is_loaded
			inputs_not_empty: not a_inputs.is_empty
			outputs_not_empty: not a_output_names.is_empty
		local
			l_input_values: MANAGED_POINTER
			l_input_name_ptrs: MANAGED_POINTER
			l_output_name_ptrs: MANAGED_POINTER
			l_c_names: ARRAYED_LIST [C_STRING]
			l_output_value: POINTER
			l_output_tensor: ONNX_TENSOR
			i: INTEGER
			l_success: BOOLEAN
			l_ptr_size: INTEGER
			l_ort_value: POINTER
		do
			l_ptr_size := {PLATFORM}.pointer_bytes
			-- Allocate C arrays for pointers
			create l_input_values.make (a_inputs.count * l_ptr_size)
			create l_input_name_ptrs.make (a_inputs.count * l_ptr_size)
			create l_output_name_ptrs.make (a_output_names.count * l_ptr_size)
			create l_c_names.make (a_inputs.count + a_output_names.count)

			l_success := True
			from i := 1 until i > a_inputs.count loop
				if attached a_inputs [i] as l_pair then
					l_ort_value := l_pair.tensor.to_ort_value (environment.api_ptr)
					l_input_values.put_pointer (l_ort_value, (i - 1) * l_ptr_size)
					if l_ort_value = default_pointer then
						l_success := False
					end
					l_c_names.force (create {C_STRING}.make (l_pair.name))
					l_input_name_ptrs.put_pointer (l_c_names.last.item, (i - 1) * l_ptr_size)
				end
				i := i + 1
			end

			-- Marshal output names
			from i := 1 until i > a_output_names.count loop
				l_c_names.force (create {C_STRING}.make (a_output_names [i]))
				l_output_name_ptrs.put_pointer (l_c_names.last.item, (i - 1) * l_ptr_size)
				i := i + 1
			end

			if not l_success then
				create Result.make_failure (1, "Failed to create input OrtValues")
			else
				l_output_value := c_run_multi (environment.api_ptr, session_ptr,
					l_input_name_ptrs.item, l_input_values.item, a_inputs.count,
					l_output_name_ptrs.item, a_output_names.count)

				if l_output_value /= default_pointer then
					create l_output_tensor.make_from_ort_value (l_output_value, environment.api_ptr)
					create Result.make_success (l_output_tensor)
					c_release_value (environment.api_ptr, l_output_value)
				else
					create Result.make_failure (2, "Multi-input ONNX inference failed")
				end
			end

			-- Clean up input OrtValues
			from i := 1 until i > a_inputs.count loop
				l_ort_value := l_input_values.read_pointer ((i - 1) * l_ptr_size)
				if l_ort_value /= default_pointer then
					c_release_value (environment.api_ptr, l_ort_value)
				end
				i := i + 1
			end
		ensure
			result_not_void: Result /= Void
		end

feature -- Inference: all outputs

	execute_all (a_inputs: ARRAYED_LIST [TUPLE [name: STRING; tensor: ONNX_TENSOR]];
			a_output_names: ARRAYED_LIST [STRING]): ONNX_RESULT
			-- Execute inference with multiple named inputs and return EVERY output named in
			-- `a_output_names', in that order (`execute_multi' returns only the first).
		require
			session_loaded: is_loaded
			inputs_not_empty: not a_inputs.is_empty
			outputs_not_empty: not a_output_names.is_empty
		local
			l_values: MANAGED_POINTER
			l_outputs: MANAGED_POINTER
			l_input_names: ARRAYED_LIST [STRING]
			l_keep: ARRAYED_LIST [C_STRING]
			l_input_name_ptrs, l_output_name_ptrs: MANAGED_POINTER
			l_tensors: ARRAYED_LIST [ONNX_TENSOR]
			l_error: ONNX_ERROR_BUFFER
			l_ort_value: POINTER
			l_ptr_size, i: INTEGER
			l_success: BOOLEAN
		do
			l_ptr_size := {PLATFORM}.pointer_bytes
			create l_keep.make (a_inputs.count + a_output_names.count)
			create l_input_names.make (a_inputs.count)
			create l_values.make (a_inputs.count * l_ptr_size)
			create l_outputs.make (a_output_names.count * l_ptr_size)
			create l_error.make
			l_success := True
			from i := 1 until i > a_inputs.count loop
				if attached a_inputs [i] as al_pair then
					l_input_names.extend (al_pair.name)
					l_ort_value := al_pair.tensor.to_ort_value (environment.api_ptr)
					l_values.put_pointer (l_ort_value, (i - 1) * l_ptr_size)
					if l_ort_value = default_pointer then
						l_success := False
					end
				end
				i := i + 1
			end
			l_input_name_ptrs := pointer_array (l_input_names, l_keep)
			l_output_name_ptrs := pointer_array (a_output_names, l_keep)

			if not l_success then
				create Result.make_failure (1, "Failed to create input OrtValues")
			elseif c_run_all (environment.api_ptr, session_ptr,
					l_input_name_ptrs.item, l_values.item, a_inputs.count,
					l_output_name_ptrs.item, a_output_names.count, l_outputs.item,
					l_error.item, l_error.capacity) then
				create l_tensors.make (a_output_names.count)
				from i := 0 until i >= a_output_names.count loop
					l_ort_value := l_outputs.read_pointer (i * l_ptr_size)
					if l_ort_value /= default_pointer then
						l_tensors.extend (create {ONNX_TENSOR}.make_from_ort_value (l_ort_value, environment.api_ptr))
						c_release_value (environment.api_ptr, l_ort_value)
					end
					i := i + 1
				end
				if l_tensors.count = a_output_names.count then
					create Result.make_success_multi (l_tensors)
				else
					create Result.make_failure (2, "ONNX Runtime returned fewer outputs than requested")
				end
			elseif l_error.is_empty then
				create Result.make_failure (2, "All-outputs ONNX inference failed")
			else
				create Result.make_failure (2, l_error.text_8)
			end

			from i := 1 until i > a_inputs.count loop
				l_ort_value := l_values.read_pointer ((i - 1) * l_ptr_size)
				if l_ort_value /= default_pointer then
					c_release_value (environment.api_ptr, l_ort_value)
				end
				i := i + 1
			end
		ensure
			result_not_void: Result /= Void
			success_has_every_output: Result.is_success implies Result.output_tensors.count = a_output_names.count
		end

feature -- Metadata

	model_metadata: ONNX_MODEL
			-- Get current model metadata.
		do
			Result := model
		ensure
			result_not_void: Result /= Void
			result_same: Result = model
		end

feature {NONE} -- Implementation

	provider_options: HASH_TABLE [STRING, STRING]
			-- Options for the provider `ep_device' selects, by key.

	free_dimensions: HASH_TABLE [INTEGER_64, STRING]
			-- Values pinned for symbolic input dimensions, by name.

	config_entries: HASH_TABLE [STRING, STRING]
			-- Session configuration entries, by key.

	pointer_array (a_strings: ARRAYED_LIST [STRING]; a_keep: ARRAYED_LIST [C_STRING]): MANAGED_POINTER
			-- A C array of `a_strings' as NUL-terminated C strings (never smaller than one slot).
			-- The C strings are added to `a_keep', which must stay alive until the C call ends.
		local
			l_c_string: C_STRING
			i, l_size: INTEGER
		do
			l_size := {PLATFORM}.pointer_bytes
			create Result.make (a_strings.count.max (1) * l_size)
			from i := 1 until i > a_strings.count loop
				create l_c_string.make (a_strings [i])
				a_keep.extend (l_c_string)
				Result.put_pointer (l_c_string.item, (i - 1) * l_size)
				i := i + 1
			end
		ensure
			result_not_void: Result /= Void
		end

feature {NONE} -- C externals

	c_create_session (a_api: POINTER; a_env: POINTER; a_path: POINTER; a_opt_level: INTEGER;
			a_device: POINTER; a_provider_keys: POINTER; a_provider_values: POINTER; a_provider_count: INTEGER;
			a_dimension_names: POINTER; a_dimension_values: POINTER; a_dimension_count: INTEGER;
			a_config_keys: POINTER; a_config_values: POINTER; a_config_count: INTEGER;
			a_error: POINTER; a_error_capacity: INTEGER): POINTER
			-- Create OrtSession* from model file path with every option the caller set:
			-- pinned dimensions, configuration entries, and (when `a_device' is not null) the
			-- provider device with its options. ONNX Runtime's message goes into `a_error'.
			-- MARKED `blocking': loading a large model takes seconds, and a collection
			-- waits for every thread in an unmarked C call, so every other processor froze
			-- with it (2026-10-11: simple_prompter's window stopped for 5 seconds while
			-- BiRefNet's 973 MB loaded). Fleet law (simple_console 2026-09-02): a C external
			-- that waits must be marked `C blocking'. Safe: every argument is C memory
			-- (C_STRING, MANAGED_POINTER, ONNX_ERROR_BUFFER, a device owned by the environment).
		external
			"C blocking inline use %"onnx_plugin.h%""
		alias
			"[
				return (EIF_POINTER)onnx_create_session_ex((const OrtApi*)$a_api, (OrtEnv*)$a_env,
					(const char*)$a_path, (int)$a_opt_level, (const void*)$a_device,
					(const char**)$a_provider_keys, (const char**)$a_provider_values, (int)$a_provider_count,
					(const char**)$a_dimension_names, (const int64_t*)$a_dimension_values, (int)$a_dimension_count,
					(const char**)$a_config_keys, (const char**)$a_config_values, (int)$a_config_count,
					(char*)$a_error, (int)$a_error_capacity);
			]"
		end

	c_run_single (a_api: POINTER; a_session: POINTER;
			a_input_name: POINTER; a_input_value: POINTER;
			a_output_name: POINTER): POINTER
			-- Run inference with single input/output.
			-- MARKED `blocking' (see `c_create_session'): a 10-second BiRefNet run froze
			-- simple_prompter's window for 10 seconds. Safe: the names are C_STRING memory and
			-- the input's data is staged in C memory by `{ONNX_TENSOR}.to_ort_value'.
		external
			"C blocking inline use %"onnxruntime_c_api.h%""
		alias
			"[
				const OrtApi* api = (const OrtApi*)$a_api;
				const char* input_names[1];
				const OrtValue* inputs[1];
				const char* output_names[1];
				OrtValue* output = NULL;

				input_names[0] = (const char*)$a_input_name;
				inputs[0] = (const OrtValue*)$a_input_value;
				output_names[0] = (const char*)$a_output_name;

				OrtStatus* status = api->Run(
					(OrtSession*)$a_session, NULL,
					input_names, inputs, 1,
					output_names, 1, &output);

				if (status != NULL) {
					api->ReleaseStatus(status);
					return (EIF_POINTER)0;
				}
				return (EIF_POINTER)output;
			]"
		end

	c_run_multi (a_api: POINTER; a_session: POINTER;
			a_input_names: POINTER; a_input_values: POINTER; a_input_count: INTEGER;
			a_output_names: POINTER; a_output_count: INTEGER): POINTER
			-- Run inference with multiple inputs, return first output.
			-- MARKED `blocking' (see `c_run_single'). Safe: the name and value arrays are
			-- MANAGED_POINTER memory and each input's data is staged in C memory.
		external
			"C blocking inline use %"onnxruntime_c_api.h%""
		alias
			"[
				const OrtApi* api = (const OrtApi*)$a_api;
				const char** input_names = (const char**)$a_input_names;
				const OrtValue** inputs = (const OrtValue**)$a_input_values;
				const char** output_names = (const char**)$a_output_names;
				int out_count = (int)$a_output_count;
				int i;

				OrtValue** outputs = (OrtValue**)calloc(out_count, sizeof(OrtValue*));

				OrtStatus* status = api->Run(
					(OrtSession*)$a_session, NULL,
					input_names, inputs, (size_t)$a_input_count,
					output_names, (size_t)out_count, outputs);

				if (status != NULL) {
					api->ReleaseStatus(status);
					free(outputs);
					return (EIF_POINTER)0;
				}

				/* Return first output, release others */
				{
					OrtValue* first_out = outputs[0];
					for (i = 1; i < out_count; i++) {
						if (outputs[i] != NULL) {
							api->ReleaseValue(outputs[i]);
						}
					}
					free(outputs);
					return (EIF_POINTER)first_out;
				}
			]"
		end

	c_run_all (a_api: POINTER; a_session: POINTER;
			a_input_names: POINTER; a_input_values: POINTER; a_input_count: INTEGER;
			a_output_names: POINTER; a_output_count: INTEGER; a_outputs: POINTER;
			a_error: POINTER; a_error_capacity: INTEGER): BOOLEAN
			-- Run inference and store EVERY requested output in `a_outputs' (one OrtValue* per
			-- name). True on success; on failure ONNX Runtime's message goes into `a_error'.
			-- MARKED `blocking' (see `c_run_single'). Safe: the name and value arrays and the
			-- output array are MANAGED_POINTER memory, and each input's data is staged in C memory.
		external
			"C blocking inline use %"onnx_plugin.h%""
		alias
			"[
				return (EIF_BOOLEAN)onnx_run_all((const OrtApi*)$a_api, (OrtSession*)$a_session,
					(const char**)$a_input_names, (const OrtValue**)$a_input_values, (int)$a_input_count,
					(const char**)$a_output_names, (int)$a_output_count, (OrtValue**)$a_outputs,
					(char*)$a_error, (int)$a_error_capacity);
			]"
		end

	c_release_session (a_api: POINTER; a_session: POINTER)
			-- Release OrtSession*.
		external
			"C inline use %"onnxruntime_c_api.h%""
		alias
			"[
				const OrtApi* api = (const OrtApi*)$a_api;
				if ($a_session != NULL) {
					api->ReleaseSession((OrtSession*)$a_session);
				}
			]"
		end

	c_release_value (a_api: POINTER; a_value: POINTER)
			-- Release OrtValue*.
		external
			"C inline use %"onnxruntime_c_api.h%""
		alias
			"[
				const OrtApi* api = (const OrtApi*)$a_api;
				if ($a_value != NULL) {
					api->ReleaseValue((OrtValue*)$a_value);
				}
			]"
		end

invariant
	model_not_void: model /= Void
	provider_not_void: provider /= Void
	optimization_valid: optimization_level >= 0 and optimization_level <= 99

end
