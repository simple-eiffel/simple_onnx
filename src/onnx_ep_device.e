note
	description: "[
		One execution provider device as ONNX Runtime reports it: an execution provider
		(such as CPUExecutionProvider or a plug-in's NvTensorRTRTXExecutionProvider)
		paired with the hardware it runs on.

		The `handle' (a const OrtEpDevice*) is owned by the environment and stays valid
		while that environment lives and the library that supplied the device stays
		registered. Do not use a device after `{ONNX_ENVIRONMENT}.unregister_provider_library'
		removed its library.
	]"
	author: "Larry Rix"

class
	ONNX_EP_DEVICE

create {ONNX_ENVIRONMENT}
	make

feature {NONE} -- Initialization

	make (a_api: POINTER; a_handle: POINTER)
			-- Describe the device `a_handle' (a const OrtEpDevice*) by asking `a_api'.
		require
			api_valid: a_api /= default_pointer
			handle_valid: a_handle /= default_pointer
		local
			l_text: POINTER
		do
			handle := a_handle
			l_text := c_ep_name (a_api, a_handle)
			if l_text /= default_pointer then
				create ep_name.make_from_c (l_text)
			else
				create ep_name.make_empty
			end
			if ep_name.is_empty then
				ep_name := "unknown"
			end
			l_text := c_ep_vendor (a_api, a_handle)
			if l_text /= default_pointer then
				create ep_vendor.make_from_c (l_text)
			else
				create ep_vendor.make_empty
			end
			l_text := c_device_vendor (a_api, a_handle)
			if l_text /= default_pointer then
				create device_vendor.make_from_c (l_text)
			else
				create device_vendor.make_empty
			end
			device_type := c_device_type (a_api, a_handle)
		ensure
			handle_set: handle = a_handle
			named: not ep_name.is_empty
		end

feature -- Access

	ep_name: STRING
			-- Execution provider name, such as "CPUExecutionProvider".

	ep_vendor: STRING
			-- Vendor of the execution provider; empty when ONNX Runtime gives none.

	device_vendor: STRING
			-- Vendor of the hardware device; empty when ONNX Runtime gives none.

	device_type: INTEGER
			-- The hardware's OrtHardwareDeviceType: `cpu_device', `gpu_device' or `npu_device'.

feature -- Status report

	is_cpu: BOOLEAN
			-- Does this device run on a processor?
		do
			Result := device_type = cpu_device
		ensure
			definition: Result = (device_type = cpu_device)
		end

	is_gpu: BOOLEAN
			-- Does this device run on a graphics processor?
		do
			Result := device_type = gpu_device
		ensure
			definition: Result = (device_type = gpu_device)
		end

	is_npu: BOOLEAN
			-- Does this device run on a neural processing unit?
		do
			Result := device_type = npu_device
		ensure
			definition: Result = (device_type = npu_device)
		end

feature -- Constants

	cpu_device: INTEGER = 0
			-- OrtHardwareDeviceType_CPU.

	gpu_device: INTEGER = 1
			-- OrtHardwareDeviceType_GPU.

	npu_device: INTEGER = 2
			-- OrtHardwareDeviceType_NPU.

feature {ONNX_SESSION, ONNX_ENVIRONMENT} -- Implementation

	handle: POINTER
			-- The const OrtEpDevice*, owned by the environment.

feature {NONE} -- C externals

	c_ep_name (a_api: POINTER; a_handle: POINTER): POINTER
			-- The execution provider name (ONNX Runtime owns the text), or null.
		external
			"C inline use %"onnx_plugin.h%""
		alias
			"return (EIF_POINTER)onnx_ep_device_ep_name((const OrtApi*)$a_api, (const void*)$a_handle);"
		end

	c_ep_vendor (a_api: POINTER; a_handle: POINTER): POINTER
			-- The execution provider's vendor (ONNX Runtime owns the text), or null.
		external
			"C inline use %"onnx_plugin.h%""
		alias
			"return (EIF_POINTER)onnx_ep_device_ep_vendor((const OrtApi*)$a_api, (const void*)$a_handle);"
		end

	c_device_vendor (a_api: POINTER; a_handle: POINTER): POINTER
			-- The hardware's vendor (ONNX Runtime owns the text), or null.
		external
			"C inline use %"onnx_plugin.h%""
		alias
			"return (EIF_POINTER)onnx_ep_device_hw_vendor((const OrtApi*)$a_api, (const void*)$a_handle);"
		end

	c_device_type (a_api: POINTER; a_handle: POINTER): INTEGER
			-- The hardware's OrtHardwareDeviceType.
		external
			"C inline use %"onnx_plugin.h%""
		alias
			"return (EIF_INTEGER)onnx_ep_device_hw_type((const OrtApi*)$a_api, (const void*)$a_handle);"
		end

invariant
	ep_name_not_empty: not ep_name.is_empty
	handle_valid: handle /= default_pointer
	vendors_not_void: ep_vendor /= Void and device_vendor /= Void

end
