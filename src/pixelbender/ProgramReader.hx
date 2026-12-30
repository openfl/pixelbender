package pixelbender;

import haxe.io.Bytes;
import haxe.io.BytesBuffer;
import haxe.io.FPHelper;

/**
	Reads byte code. How it is laid out was learned from `format.pbj` of the
	Haxe library `format`, whose notice is in LICENSE.md; what each byte may be
	is what Adobe AIR 32 takes, as answers/loading.json has it.

	It keeps nothing larger than the bytes are, and reads each of them once.
**/
class ProgramReader
{
	private static inline var KIND_INPUT:Int = 1;
	private static inline var KIND_PARAMETER:Int = 2;
	private static inline var KIND_VALUE:Int = 3;

	private var bytes:Bytes;
	private var elses:Array<Bool>;
	// What each name in Shader.data is
	private var kinds:Map<String, Int>;
	private var lastParameter:Parameter;
	private var position:Int;
	private var program:Program;

	public function new(bytes:Bytes)
	{
		this.bytes = bytes;
	}

	public function read():Program
	{
		elses = [];
		kinds = new Map();
		lastParameter = null;
		position = 0;
		program = new Program();

		while (position < bytes.length)
		{
			readItem();
		}

		if (program.output == null) refuse("The program has no result");
		if (elses.length > 0) refuse("An if has no end");

		return program;
	}

	private function readItem():Void
	{
		// The player asks for as many bytes as an instruction has, however short the item is
		if (bytes.length - position < 8)
		{
			position = bytes.length;
			end();
		}

		var opcode:Opcode = readByte();

		switch (opcode)
		{
			case VERSION:
				var version = readByte() | (readByte() << 8) | (readByte() << 16) | (readByte() << 24);
				if (version != 1) refuse("The version is " + version);

			case NAME:
				setName(readText(readShort()));

			case KERNEL_METADATA:
				var type:ValueType = bytes.get(position);
				if (type != INT && type != STRING) refuse("The program has metadata of a type that it can't have");
				var item = readMetadata();

				if (item.name == "name" && item.text != null)
				{
					setName(item.text);
				}
				else
				{
					kinds.set(item.name, KIND_VALUE);
					forget(item.name);
					program.metadata.push(item);
				}

			case PARAMETER:
				readParameter();

			case PARAMETER_METADATA:
				var item = readMetadata();
				// That of a picture, a result or nothing at all is nowhere to be seen
				if (lastParameter != null) lastParameter.metadata.push(item);

			case TEXTURE:
				var index = readByte();
				var channels = readByte();
				var name = readString();
				claim(name, KIND_INPUT);
				program.places.set(index, program.inputs.length);
				program.inputs.push(new Input(name, index, channels));
				lastParameter = null;

			default:
				readInstruction(opcode);
		}
	}

	private function readParameter():Void
	{
		var qualifier = readByte();
		var type:ValueType = readByte();
		var register = readShort();
		var mask = readByte() & 15;
		var parameter = new Parameter(readString(), type, register & 0x7FFF, register >= 0x8000, mask);
		lastParameter = null;

		if (qualifier == 2)
		{
			if (!type.isFloat() || type.matrixSize > 0) refuse("The result has a type that it can't have");
			program.output = parameter;
			return;
		}

		if (type == STRING) refuse("The parameter " + parameter.name + " is a string");

		if (parameter.name == "_OutCoord")
		{
			if (qualifier != 1 || type != FLOAT2) refuse("_OutCoord isn't a float2 that goes in");
			program.coordinates.push(parameter);
			return;
		}

		claim(parameter.name, KIND_PARAMETER);
		program.parameters.push(parameter);
		lastParameter = parameter;
	}

	private function readMetadata():Metadata
	{
		var type:ValueType = readByte();
		var name = readString(type != STRING);

		if (type == STRING) return new Metadata(name, type, null, readString());
		if (type.length == 0) refuse("The metadata " + name + " has a type that there isn't");

		var numbers = [];

		for (i in 0...type.length)
		{
			numbers.push(type.isFloat() ? readFloat() : readShort());
		}

		return new Metadata(name, type, numbers, null);
	}

	private function readInstruction(opcode:Opcode):Void
	{
		var instruction = null;

		switch (opcode)
		{
			case LOAD:
				var register = readShort();
				var mask = readByte();
				var isInt = register >= 0x8000;
				var number:Float;

				if (isInt)
				{
					// The player keeps no more of it than this
					number = readShort();
					skip(2);
				}
				else
				{
					number = readFloat();
				}

				instruction = new Instruction(opcode, register & 0x7FFF, isInt, mask, [], number);

			case SELECT:
				var register = readShort();
				var mask = readByte();
				var sources = [];

				if (mask & 15 != 0) refuse("A select is about one number");

				for (i in 0...3)
				{
					sources.push(readOperand());
					// What these bytes mean is nowhere to be found. The player was asked for some values only.
					if (readByte() > 1 && i > 0) refuse("A select has bytes that it can't have");
				}

				instruction = new Instruction(opcode, register & 0x7FFF, register >= 0x8000, mask, sources);

			case IF:
				skip(3);
				var condition = readOperand();
				skip(1);
				instruction = new Instruction(opcode, 0, false, 0, [condition]);
				elses.push(false);
				if (elses.length > program.depth) program.depth = elses.length;

			case ELSE:
				skip(7);
				if (elses.length == 0 || elses[elses.length - 1]) refuse("An else has no if");
				elses[elses.length - 1] = true;
				instruction = new Instruction(opcode);

			case END_IF:
				skip(7);
				if (elses.length == 0) refuse("An end has no if");
				elses.pop();
				instruction = new Instruction(opcode);

			default:
				if ((opcode : Int) > 0x3E) refuse("There is no instruction " + opcode);

				var register = readShort();
				var mask = readByte();
				var source = readOperand();
				instruction = new Instruction(opcode, register & 0x7FFF, register >= 0x8000, mask, [source], 0, readByte());
		}

		if (!isValid(instruction)) refuse("The instruction " + opcode + " has registers or channels that it can't have");
		program.code.push(instruction);
	}

	private static function isValid(instruction:Instruction):Bool
	{
		var isInt = instruction.isInt;
		var isMatrix = instruction.matrixSize > 0;
		var count = instruction.channels.length;
		var size = instruction.size;
		var isVector = !isMatrix && count == size;
		var fromInt = instruction.sources.length > 0 && instruction.sources[0].isInt;
		var isFloats = !isInt && !fromInt;
		var isSame = isInt == fromInt;

		return switch (instruction.opcode)
		{
			case NOP:
				isVector || (isMatrix && isFloats);

			case ADD, SUBTRACT, MULTIPLY, MOVE:
				(isVector && isSame) || (isMatrix && isFloats && count == 0);

			case RECIPROCAL, MATRIX_MATRIX_MULTIPLY:
				isFloats && (isVector || (isMatrix && count == 0));

			case DIVIDE, LESS_THAN, LESS_THAN_EQUAL:
				isVector && isSame;

			case FLOAT_TO_INT:
				isVector && isInt && !fromInt;

			case INT_TO_FLOAT:
				isVector && !isInt && fromInt;

			case VECTOR_MATRIX_MULTIPLY, MATRIX_VECTOR_MULTIPLY:
				(isVector && size == 1) || (isFloats && isMatrix && count == instruction.matrixSize);

			case NORMALIZE:
				isFloats && size >= 2 && (isMatrix || count == size);

			case LENGTH:
				isFloats && !isMatrix && size >= 2 && count == 1;

			case DISTANCE:
				isFloats && isVector && size >= 2;

			case CROSS_PRODUCT:
				isFloats && isVector && size == 3;

			case EQUAL, NOT_EQUAL:
				(isVector && isSame) || (isMatrix && isFloats);

			case LOGICAL_NOT, LOGICAL_AND, LOGICAL_OR, LOGICAL_XOR:
				isVector && size == 1 && isInt && fromInt;

			case SAMPLE_NEAREST, SAMPLE_LINEAR:
				!isInt && ((!isMatrix && size == 2) || (isMatrix && !fromInt));

			case LOAD:
				!isMatrix;

			case SELECT:
				fromInt && instruction.sources[1].isInt == isInt && instruction.sources[2].isInt == isInt;

			case IF:
				fromInt;

			case ELSE, END_IF:
				true;

			case FLOAT_TO_BOOL:
				isInt && !fromInt && !isMatrix;

			case BOOL_TO_FLOAT, BOOL_TO_INT:
				!isInt && fromInt;

			case INT_TO_BOOL:
				isInt && fromInt && !isMatrix;

			case VECTOR_EQUAL, VECTOR_NOT_EQUAL:
				isSame && !isMatrix;

			case BOOL_ANY, BOOL_ALL:
				isInt && fromInt;

			default:
				isFloats && isVector;
		}
	}

	private function readOperand():Operand
	{
		var register = readShort();
		return new Operand(register & 0x7FFF, register >= 0x8000, readByte());
	}

	// A parameter or a picture may have the name of an earlier one of its kind, but of nothing else
	private function claim(name:String, kind:Int):Void
	{
		if (kinds.exists(name) && kinds.get(name) != kind) refuse("The name " + name + " is that of something else already");
		kinds.set(name, kind);
	}

	// A name that comes twice stands for the later one. Its parameters and pictures stay in the program, where
	// nothing can set them.
	private function forget(name:String):Void
	{
		for (i in 0...program.metadata.length)
		{
			if (program.metadata[i].name == name)
			{
				program.metadata.splice(i, 1);
				return;
			}
		}
	}

	private function setName(name:String):Void
	{
		kinds.set("name", KIND_VALUE);
		program.name = name;
	}

	private inline function readByte():Int
	{
		if (position >= bytes.length) end();
		return bytes.get(position++);
	}

	private function readShort():Int
	{
		var low = readByte();
		return low | (readByte() << 8);
	}

	private function readFloat():Float
	{
		var high = readByte() << 8;
		high |= readByte();
		var low = readByte() << 8;
		low |= readByte();
		return FPHelper.i32ToFloat((high << 16) | low);
	}

	private function readString(numbersFollow:Bool = false):String
	{
		var last = position;
		while (last < bytes.length && bytes.get(last) != 0) last++;

		if (last == bytes.length)
		{
			position = last;
			if (numbersFollow) end();
			refuse("A name has no end");
		}

		var text = readText(last - position);
		position++;
		return text;
	}

	// Names are UTF-8, and a byte that isn't is a character of its own
	private function readText(length:Int):String
	{
		if (length > bytes.length - position)
		{
			position = bytes.length;
			end();
		}

		var last = position + length;
		var text = new BytesBuffer();

		while (position < last)
		{
			var first = bytes.get(position++);
			var count = first >= 0xF0 && first < 0xF5 ? 3 : first >= 0xE0 && first < 0xF0 ? 2 : first >= 0xC2 && first < 0xE0 ? 1 : 0;
			var isWhole = first < 0x80 || (count > 0 && position + count <= last);

			for (i in 0...count)
			{
				if (isWhole && bytes.get(position + i) & 0xC0 != 0x80) isWhole = false;
			}

			if (isWhole)
			{
				text.addByte(first);

				for (i in 0...count)
				{
					text.addByte(bytes.get(position++));
				}
			}
			else
			{
				text.addByte(0xC0 | (first >> 6));
				text.addByte(0x80 | (first & 0x3F));
			}
		}

		return text.getBytes().toString();
	}

	private inline function skip(count:Int):Void
	{
		for (i in 0...count) readByte();
	}

	private function end():Void
	{
		throw new ProgramError(ProgramError.END_OF_FILE, "The byte code ends too early", position);
	}

	private function refuse(message:String):Void
	{
		throw new ProgramError(ProgramError.INVALID, message, position);
	}
}
