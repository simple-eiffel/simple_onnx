note
	description: "ONNX Runtime environment (global singleton)"
	author: "Larry Rix"

class
	ONNX_ENVIRONMENT

create
	make

feature {NONE} -- Initialization

	make
			-- Initialize ONNX Runtime environment. An onnxruntime.dll older than the headers
			-- simple_onnx was built with has no API of that version: then no environment is
			-- created and `is_ready' is False. (Windows 11 ships an older one in System32,
			-- which loads unless ours sits beside the exe.)
		do
			api_ptr := c_get_api
			if api_ptr /= default_pointer then
				env_ptr := c_create_env (api_ptr)
			end
			available_providers := create_provider_list
			create ep_devices.make (4)
			create registered_names.make (2)
			last_call_succeeded := True
			refresh_ep_devices
		ensure
			no_env_without_api: api_ptr = default_pointer implies env_ptr = default_pointer
		end

feature -- Access

	api_ptr: POINTER
			-- Pointer to const OrtApi* structure.

	env_ptr: POINTER
			-- Pointer to OrtEnv* instance.

	available_providers: ARRAYED_LIST [STRING]
			-- List of available execution providers on this system: the built-in processor
			-- provider plus the execution provider name of every device in `ep_devices'.

	ep_devices: ARRAYED_LIST [ONNX_EP_DEVICE]
			-- Every device ONNX Runtime reports: the built-in ones plus those of each registered
			-- plug-in library. Filled at `make', refreshed after `register_provider_library' and
			-- `unregister_provider_library'. Empty when `supports_plugin_providers' is False.

	ep_device_named (a_ep_name: READABLE_STRING_GENERAL): detachable ONNX_EP_DEVICE
			-- The first device in `ep_devices' whose `ep_name' is `a_ep_name', if any.
		require
			name_not_empty: not a_ep_name.is_empty
		do
			across ep_devices as ic until Result /= Void loop
				if a_ep_name.same_string (ic.ep_name) then
					Result := ic
				end
			end
		ensure
			found_is_listed: attached Result as al_found implies ep_devices.has (al_found)
			found_matches: attached Result as al_device implies a_ep_name.same_string (al_device.ep_name)
		end

	registered_libraries: ARRAYED_LIST [STRING_32]
			-- Registration names of the plug-in libraries registered through this environment.
		do
			create Result.make (registered_names.count)
			Result.compare_objects
			Result.append (registered_names)
		ensure
			same_count: Result.count = registered_names.count
		end

	last_call_succeeded: BOOLEAN
			-- Did the last `register_provider_library' or `unregister_provider_library' succeed?

	last_error: detachable STRING_32
			-- ONNX Runtime's own message when the last registration call failed; Void otherwise.

	is_ready: BOOLEAN
			-- Did the loaded onnxruntime.dll provide this build's API and an environment?
		do
			Result := api_ptr /= default_pointer and env_ptr /= default_pointer
		end

	is_provider_available (a_name: STRING): BOOLEAN
			-- Is execution provider `a_name` available?
		require
			name_not_void: a_name /= Void
			name_not_empty: not a_name.is_empty
		do
			Result := available_providers.has (a_name)
		end

	is_registered (a_name: READABLE_STRING_GENERAL): BOOLEAN
			-- Is a plug-in library registered under `a_name'?
		require
			name_not_empty: not a_name.is_empty
		do
			across registered_names as ic until Result loop
				Result := a_name.same_string (ic)
			end
		end

	supports_plugin_providers: BOOLEAN
			-- Were the ONNX Runtime headers this library was compiled against new enough
			-- (API version 22) to have plug-in execution providers?
		do
			Result := c_plugin_supported
		end

	version_info: STRING
			-- ONNX Runtime version string.
		local
			l_ptr: POINTER
		do
			l_ptr := c_get_version_string
			if l_ptr /= default_pointer then
				create Result.make_from_c (l_ptr)
			else
				Result := "unknown"
			end
		end

feature -- Plug-in providers

	register_provider_library (a_registration_name, a_library_path: READABLE_STRING_GENERAL)
			-- Register the execution provider library at `a_library_path' under
			-- `a_registration_name', then refresh `ep_devices'. Sets `last_call_succeeded' and,
			-- on failure, `last_error' (ONNX Runtime's message).
			-- On Windows this first calls SetDllDirectoryW with the library's folder, because a
			-- plug-in keeps its sibling DLLs there. That setting is PROCESS-WIDE: it stays in
			-- force for every later DLL search in this process, and a later registration
			-- replaces it.
		require
			ready: is_ready
			name_not_empty: not a_registration_name.is_empty
			path_not_empty: not a_library_path.is_empty
			not_yet_registered: not is_registered (a_registration_name)
		local
			l_utf: UTF_CONVERTER
			l_name, l_path: C_STRING
			l_error: ONNX_ERROR_BUFFER
		do
			create l_utf
			create l_name.make (l_utf.string_32_to_utf_8_string_8 (a_registration_name.to_string_32))
			create l_path.make (l_utf.string_32_to_utf_8_string_8 (a_library_path.to_string_32))
			create l_error.make
			last_call_succeeded := c_register (api_ptr, env_ptr, l_name.item, l_path.item, l_error.item, l_error.capacity)
			if last_call_succeeded then
				last_error := Void
				registered_names.extend (a_registration_name.to_string_32)
				refresh_ep_devices
			else
				last_error := l_error.text
			end
		ensure
			success_registers: last_call_succeeded implies is_registered (a_registration_name)
			success_has_no_error: last_call_succeeded implies last_error = Void
			failure_has_error: not last_call_succeeded implies (attached last_error as al_error and then not al_error.is_empty)
			failure_leaves_unregistered: not last_call_succeeded implies not is_registered (a_registration_name)
		end

	unregister_provider_library (a_registration_name: READABLE_STRING_GENERAL)
			-- Unregister the library registered as `a_registration_name', then refresh `ep_devices'.
			-- No session built on one of its devices may still be loaded, and its ONNX_EP_DEVICE
			-- objects must no longer be used. Sets `last_call_succeeded' and, on failure, `last_error'.
		require
			ready: is_ready
			name_not_empty: not a_registration_name.is_empty
			registered: is_registered (a_registration_name)
		local
			l_utf: UTF_CONVERTER
			l_name: C_STRING
			l_error: ONNX_ERROR_BUFFER
		do
			create l_utf
			create l_name.make (l_utf.string_32_to_utf_8_string_8 (a_registration_name.to_string_32))
			create l_error.make
			last_call_succeeded := c_unregister (api_ptr, env_ptr, l_name.item, l_error.item, l_error.capacity)
			if last_call_succeeded then
				last_error := Void
				from registered_names.start until registered_names.after loop
					if a_registration_name.same_string (registered_names.item) then
						registered_names.remove
					else
						registered_names.forth
					end
				end
				refresh_ep_devices
			else
				last_error := l_error.text
			end
		ensure
			success_unregisters: last_call_succeeded implies not is_registered (a_registration_name)
			success_has_no_error: last_call_succeeded implies last_error = Void
			failure_has_error: not last_call_succeeded implies (attached last_error as al_error and then not al_error.is_empty)
			failure_keeps_registration: not last_call_succeeded implies is_registered (a_registration_name)
		end

feature {NONE} -- Implementation

	registered_names: ARRAYED_LIST [STRING_32]
			-- Registration names, in registration order.

	refresh_ep_devices
			-- Rebuild `ep_devices' and `available_providers' from what ONNX Runtime reports now.
		local
			l_count, i: INTEGER
			l_handle: POINTER
			l_device: ONNX_EP_DEVICE
		do
			create ep_devices.make (4)
			available_providers := create_provider_list
			if is_ready and then c_plugin_supported then
				l_count := c_ep_device_count (api_ptr, env_ptr)
				from i := 0 until i >= l_count loop
					l_handle := c_ep_device_at (api_ptr, env_ptr, i)
					if l_handle /= default_pointer then
						create l_device.make (api_ptr, l_handle)
						ep_devices.extend (l_device)
						if not available_providers.has (l_device.ep_name) then
							available_providers.extend (l_device.ep_name.twin)
						end
					end
					i := i + 1
				end
			end
		ensure
			cpu_still_available: available_providers.has ("CPUExecutionProvider")
		end

	create_provider_list: ARRAYED_LIST [STRING]
			-- Create list of available providers.
		do
			create Result.make (5)
			Result.compare_objects
			Result.force ("CPUExecutionProvider")
		end

feature {NONE} -- C externals

	c_get_api: POINTER
			-- Get OrtApi* pointer.
		external
			"C inline use %"onnxruntime_c_api.h%""
		alias
			"[
				const OrtApiBase* base = OrtGetApiBase();
				return (EIF_POINTER)base->GetApi(ORT_API_VERSION);
			]"
		end

	c_create_env (a_api: POINTER): POINTER
			-- Create OrtEnv* using the API.
		external
			"C inline use %"onnxruntime_c_api.h%""
		alias
			"[
				const OrtApi* api = (const OrtApi*)$a_api;
				OrtEnv* env = NULL;
				OrtStatus* status = api->CreateEnv(ORT_LOGGING_LEVEL_WARNING, "simple_onnx", &env);
				if (status != NULL) {
					api->ReleaseStatus(status);
					return (EIF_POINTER)0;
				}
				return (EIF_POINTER)env;
			]"
		end

	c_get_version_string: POINTER
			-- Get ONNX Runtime build info string.
		external
			"C inline use %"onnxruntime_c_api.h%""
		alias
			"[
				return (EIF_POINTER)OrtGetApiBase()->GetVersionString();
			]"
		end

	c_release_env (a_api: POINTER; a_env: POINTER)
			-- Release OrtEnv*.
		external
			"C inline use %"onnxruntime_c_api.h%""
		alias
			"[
				const OrtApi* api = (const OrtApi*)$a_api;
				if ($a_env != NULL) {
					api->ReleaseEnv((OrtEnv*)$a_env);
				}
			]"
		end

	c_plugin_supported: BOOLEAN
			-- Do the compiled headers have the plug-in provider API (version 22 and up)?
		external
			"C inline use %"onnx_plugin.h%""
		alias
			"return (EIF_BOOLEAN)onnx_plugin_supported();"
		end

	c_register (a_api, a_env, a_name, a_path, a_buffer: POINTER; a_capacity: INTEGER): BOOLEAN
			-- Register a plug-in library; the message of a failure goes into `a_buffer'.
			-- MARKED `blocking': loading a plug-in and its sibling DLLs takes time. Safe: every
			-- argument is C memory.
		external
			"C blocking inline use %"onnx_plugin.h%""
		alias
			"return (EIF_BOOLEAN)onnx_register_library((const OrtApi*)$a_api, (OrtEnv*)$a_env, (const char*)$a_name, (const char*)$a_path, (char*)$a_buffer, (int)$a_capacity);"
		end

	c_unregister (a_api, a_env, a_name, a_buffer: POINTER; a_capacity: INTEGER): BOOLEAN
			-- Unregister a plug-in library; the message of a failure goes into `a_buffer'.
			-- MARKED `blocking' (see `c_register'). Safe: every argument is C memory.
		external
			"C blocking inline use %"onnx_plugin.h%""
		alias
			"return (EIF_BOOLEAN)onnx_unregister_library((const OrtApi*)$a_api, (OrtEnv*)$a_env, (const char*)$a_name, (char*)$a_buffer, (int)$a_capacity);"
		end

	c_ep_device_count (a_api, a_env: POINTER): INTEGER
			-- How many devices ONNX Runtime lists.
		external
			"C inline use %"onnx_plugin.h%""
		alias
			"return (EIF_INTEGER)onnx_ep_device_count((const OrtApi*)$a_api, (OrtEnv*)$a_env);"
		end

	c_ep_device_at (a_api, a_env: POINTER; a_index: INTEGER): POINTER
			-- The const OrtEpDevice* at the zero-based `a_index', or null.
		external
			"C inline use %"onnx_plugin.h%""
		alias
			"return (EIF_POINTER)onnx_ep_device_at((const OrtApi*)$a_api, (OrtEnv*)$a_env, (int)$a_index);"
		end

end
