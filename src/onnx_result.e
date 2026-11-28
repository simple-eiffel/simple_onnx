note
	description: "ONNX inference result (success or error)"
	author: "Larry Rix"

class
	ONNX_RESULT

create
	make_success,
	make_success_multi,
	make_failure

feature {NONE} -- Initialization

	make_success (a_tensor: ONNX_TENSOR)
			-- Create successful result with output `a_tensor`.
		require
			tensor_not_void: a_tensor /= Void
		do
			output_tensor := a_tensor
			create output_tensors.make (1)
			output_tensors.extend (a_tensor)
			is_success := True
			error_code := 0
			error_message := ""
		ensure
			is_success_set: is_success
			output_set: output_tensor = a_tensor
			no_error: error_code = 0
			one_output: output_tensors.count = 1 and then output_tensors.first = a_tensor
		end

	make_success_multi (a_tensors: ARRAYED_LIST [ONNX_TENSOR])
			-- Create successful result holding every output in `a_tensors`, in order.
			-- `output_tensor` is the first of them.
		require
			tensors_not_void: a_tensors /= Void
			tensors_not_empty: not a_tensors.is_empty
		do
			output_tensor := a_tensors.first
			create output_tensors.make (a_tensors.count)
			output_tensors.append (a_tensors)
			is_success := True
			error_code := 0
			error_message := ""
		ensure
			is_success_set: is_success
			first_is_output: output_tensor = a_tensors.first
			all_kept: output_tensors.count = a_tensors.count
			no_error: error_code = 0
		end

	make_failure (a_code: INTEGER; a_message: STRING)
			-- Create failure result with error `a_code` and `a_message`.
		require
			code_nonzero: a_code /= 0
			message_not_void: a_message /= Void
		do
			is_success := False
			error_code := a_code
			error_message := a_message.twin
			output_tensor := Void
			create output_tensors.make (0)
		ensure
			is_failure: not is_success
			error_code_set: error_code = a_code
			error_message_set: error_message.same_string (a_message)
			no_output: output_tensor = Void
			no_outputs: output_tensors.is_empty
		end

feature -- Access

	is_success: BOOLEAN
			-- Did inference succeed?

	output_tensor: detachable ONNX_TENSOR
			-- Output tensor (only if successful).

	output_tensors: ARRAYED_LIST [ONNX_TENSOR]
			-- Every output tensor, in the order requested (only if successful; empty otherwise).
			-- The first is `output_tensor`.

	error_code: INTEGER
			-- Error code (0 = success, >0 = failure).

	error_message: STRING
			-- Human-readable error message.

feature -- Queries

	status: STRING
			-- Human-readable status.
		do
			if is_success then
				Result := "Success"
			else
				Result := "Failure (code: " + error_code.out + ")"
			end
		ensure
			result_not_empty: not Result.is_empty
		end

	summary: STRING
			-- Concise summary of result.
		do
			if is_success then
				Result := "Inference succeeded. Output shape: "
				if attached output_tensor as ot then
					Result.append (ot.shape.to_string)
				end
			else
				Result := "Inference failed: " + error_message
			end
		ensure
			result_not_empty: not Result.is_empty
		end

invariant
	success_xor_error: is_success xor (error_code /= 0)
	success_has_output: is_success implies output_tensor /= Void
	failure_has_code: (not is_success) implies error_code /= 0
	error_message_not_void: error_message /= Void

end
