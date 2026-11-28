note
	description: "[
		A C buffer ONNX Runtime's error message is copied into by the plug-in and session
		helpers in onnx_plugin.h. The message is UTF-8 text, NUL terminated.
	]"
	author: "Larry Rix"

class
	ONNX_ERROR_BUFFER

create
	make

feature {NONE} -- Initialization

	make
			-- Create an empty buffer.
		do
			create storage.make (capacity)
			reset
		ensure
			empty: is_empty
		end

feature -- Access

	item: POINTER
			-- The C buffer (`capacity' bytes), for passing to a C external.
		do
			Result := storage.item
		ensure
			result_valid: Result /= default_pointer
		end

	capacity: INTEGER = 2048
			-- Bytes in the buffer, the terminating NUL included.

	text_8: STRING_8
			-- The message as C wrote it (UTF-8 bytes); empty when none.
		local
			l_c_string: C_STRING
		do
			create l_c_string.make_by_pointer (storage.item)
			Result := l_c_string.string
		ensure
			result_not_void: Result /= Void
		end

	text: STRING_32
			-- The message decoded from UTF-8; empty when none.
		local
			l_utf: UTF_CONVERTER
		do
			create l_utf
			Result := l_utf.utf_8_string_8_to_string_32 (text_8)
		ensure
			result_not_void: Result /= Void
		end

feature -- Status report

	is_empty: BOOLEAN
			-- Has no message been written?
		do
			Result := storage.read_natural_8 (0) = 0
		end

feature -- Basic operations

	reset
			-- Forget the message.
		do
			storage.put_natural_8 (0, 0)
		ensure
			empty: is_empty
		end

feature {NONE} -- Implementation

	storage: MANAGED_POINTER
			-- The bytes.

invariant
	storage_not_void: storage /= Void
	capacity_positive: capacity > 0

end
