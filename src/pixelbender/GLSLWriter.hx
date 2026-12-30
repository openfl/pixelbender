package pixelbender;

/**
	Writes the fragment shader of a program.

	The players work one channel after the other, from red to alpha, and each
	sees what those before it have written. That only matters where a register
	is read that is written too, so only then is it written like that here.
**/
class GLSLWriter
{
	private static inline var CHANNELS:String = "xyzw";

	private var body:StringBuf;
	private var depth:Int;
	private var helpers:GLSLHelpers;
	private var inputNames:Array<String>;
	private var parameterNames:Array<String>;
	private var program:Program;
	private var registers:Map<String, Bool>;
	private var registerNames:Array<String>;

	public function new(program:Program, inputNames:Array<String>, parameterNames:Array<String>)
	{
		this.program = program;
		this.inputNames = inputNames;
		this.parameterNames = parameterNames;
	}

	public function write():String
	{
		body = new StringBuf();
		depth = 1;
		helpers = new GLSLHelpers();
		registers = new Map();
		registerNames = [];

		for (i in 0...program.parameters.length)
		{
			writeParameter(program.parameters[i], parameterNames[i]);
		}

		// They come after the parameters, which matters for a register that both have
		for (parameter in program.coordinates)
		{
			line(getRegister(parameter.register, parameter.isInt) + "." + letter(getMaskChannel(parameter.mask, 0)) + " = "
				+ convert("pb_place.x", false, parameter.isInt) + ";");
			line(getRegister(parameter.register, parameter.isInt) + "." + letter(getMaskChannel(parameter.mask, 1)) + " = "
				+ convert("pb_place.y", false, parameter.isInt) + ";");
		}

		if (program.canRun())
		{
			for (instruction in program.code)
			{
				writeInstruction(instruction);
			}
		}

		var result = getResult();
		var source = new StringBuf();

		source.add("#ifdef GL_ES\n#ifdef GL_FRAGMENT_PRECISION_HIGH\nprecision highp float;\nprecision highp int;\n#endif\n#endif\n\n");

		for (i in 0...program.inputs.length)
		{
			source.add("uniform sampler2D " + inputNames[i] + ";\n");
			// Two spaces hide it from OpenFL, which would show it among the parameters
			source.add("uniform  vec4 " + GLSLSource.getSizeName(i) + ";\n");
		}

		for (i in 0...program.parameters.length)
		{
			var type = program.parameters[i].type;
			var name = getTypeName(type);

			if (type.isBool())
			{
				// For OpenFL it is a Bool, but in Flash it can be any whole number. Two spaces hide the second from OpenFL
				source.add("#ifdef PB_BOOL\nuniform " + name + " " + parameterNames[i] + ";\n#else\nuniform  "
					+ (type.length == 1 ? "int " : "ivec" + type.length + " ") + parameterNames[i] + ";\n#endif\n");
			}
			else if (name != null)
			{
				source.add("uniform " + name + " " + parameterNames[i] + ";\n");
			}
		}

		source.add("uniform vec4 " + GLSLSource.FILTER_AREA + ";\nuniform bool openfl_HasColorTransform;\nuniform bool " + GLSLSource.NUMBERS + ";\n\n");
		source.add("varying float openfl_Alphav;\nvarying vec4 openfl_ColorMultiplierv;\nvarying vec4 openfl_ColorOffsetv;\nvarying vec2 pb_place;\n\n");
		source.add(helpers.getSource());
		source.add("void main(void)\n{\n");

		for (name in registerNames)
		{
			source.add("\t" + (registers.get(name) ? "ivec4 " + name + " = ivec4(0);\n" : "vec4 " + name + " = vec4(0.0);\n"));
		}

		source.add(body.toString());
		source.add("\n\tvec4 pb_result = " + result + ";\n");
		source.add(END);

		return source.toString();
	}

	private function writeParameter(parameter:Parameter, name:String):Void
	{
		var type = parameter.type;
		var isWhole = !type.isFloat();
		var matrix = type.matrixSize;

		if (matrix == 2)
		{
			// Both columns are in one register
			for (i in 0...4)
			{
				var target = getRegister(parameter.register, parameter.isInt) + "." + letter(i);
				line(target + " = " + convert(name + "[" + (i >> 1) + "]." + letter(i & 1), false, parameter.isInt) + ";");
			}
		}
		else if (matrix > 0)
		{
			for (i in 0...matrix)
			{
				for (j in 0...matrix)
				{
					var target = getRegister(parameter.register + i, parameter.isInt) + "." + letter(j);
					line(target + " = " + convert(name + "[" + i + "]." + letter(j), false, parameter.isInt) + ";");
				}
			}
		}
		else
		{
			var length = type.length;

			for (i in 0...length)
			{
				var value = length == 1 ? name : name + "." + letter(i);
				line(getRegister(parameter.register, parameter.isInt) + "." + letter(getMaskChannel(parameter.mask, i)) + " = "
					+ convert(value, isWhole, parameter.isInt) + ";");
			}
		}
	}

	private function writeInstruction(instruction:Instruction):Void
	{
		var channels = instruction.channels;
		var source = instruction.sources.length > 0 ? instruction.sources[0] : null;

		switch (instruction.opcode)
		{
			case NOP:

			case ADD:
				writeEach(instruction, "$ + #");
			case SUBTRACT:
				writeEach(instruction, "$ - #");
			case MULTIPLY:
				writeEach(instruction, "$ * #");
			case MOVE:
				writeEach(instruction, "#");
			case RECIPROCAL:
				writeEach(instruction, "1.0 / #");

			case DIVIDE:
				if (instruction.isInt)
				{
					helpers.add("divide");
					writeEach(instruction, "pb_divide($, #)", true);
				}
				else
				{
					writeEach(instruction, "$ / #");
				}

			case ATAN2:
				helpers.add("atan2");
				writeEach(instruction, "pb_atan2($, #)", true);
			case POW:
				helpers.add("pow");
				writeEach(instruction, "pb_pow($, #)", true);
			case MOD:
				helpers.add("mod");
				writeEach(instruction, "pb_mod($, #)", true);

			case MIN:
				writeEach(instruction, "min(#, $)");
			case MAX:
				writeEach(instruction, "max(#, $)");
			case STEP:
				writeEach(instruction, "step(#, $)");
			case SIN:
				writeEach(instruction, "sin(#)");
			case COS:
				writeEach(instruction, "cos(#)");
			case TAN:
				writeEach(instruction, "tan(#)");
			case ASIN:
				helpers.add("atan2");
				writeEach(instruction, "pb_atan2(#, sqrt((1.0 - #) * (1.0 + #)))", true);
			case ACOS:
				helpers.add("atan2");
				writeEach(instruction, "pb_atan2(sqrt((1.0 - #) * (1.0 + #)), #)", true);
			case ATAN:
				helpers.add("atan2");
				writeEach(instruction, "pb_atan2(#, 1.0)", true);
			case EXP:
				writeEach(instruction, "exp(#)");
			case EXP2:
				writeEach(instruction, "exp2(#)");
			case LOG:
				writeEach(instruction, "log(#)");
			case LOG2:
				writeEach(instruction, "log2(#)");
			case SQRT:
				writeEach(instruction, "sqrt(#)");
			case RSQRT:
				writeEach(instruction, "inversesqrt(#)");
			case ABS:
				writeEach(instruction, "abs(#)");
			case SIGN:
				writeEach(instruction, "sign(#)");
			case FLOOR:
				writeEach(instruction, "floor(#)");
			case CEIL:
				writeEach(instruction, "ceil(#)");
			case FRACT:
				writeEach(instruction, "fract(#)");

			case FLOAT_TO_INT:
				helpers.add("round");
				writeEach(instruction, "pb_round(#)", true);
			case INT_TO_FLOAT:
				writeEach(instruction, channels.length == 1 ? "float(#)" : "vec" + channels.length + "(#)");

			case MATRIX_MATRIX_MULTIPLY:
				if (instruction.matrixSize > 0) writeMatrixProduct(instruction);
				else writeEach(instruction, "#");

			case VECTOR_MATRIX_MULTIPLY:
				if (instruction.matrixSize > 0)
				{
					var target = getTarget(instruction);
					line(target + " = " + target + " * " + getMatrix(source.register, instruction.matrixSize) + ";");
				}

			case MATRIX_VECTOR_MULTIPLY:
				if (instruction.matrixSize > 0)
				{
					var target = getTarget(instruction);
					line(target + " = " + getMatrix(source.register, instruction.matrixSize) + " * " + target + ";");
				}

			case NORMALIZE:
				writeNormalize(instruction);

			case LENGTH:
				line(getFirst(instruction) + " = length(" + read(source, instruction.size) + ");");
			case DISTANCE:
				writeSum(instruction, "distance");
			case DOT_PRODUCT:
				writeSum(instruction, "dot");
			case CROSS_PRODUCT:
				var target = getTarget(instruction);
				line(target + " = cross(" + target + ", " + read(source, 3) + ");");

			case EQUAL, NOT_EQUAL:
				writeEqual(instruction);

			case LESS_THAN:
				writeComparison(instruction, "<");
			case LESS_THAN_EQUAL:
				writeComparison(instruction, "<=");
			case VECTOR_EQUAL:
				writeComparison(instruction, "==");
			case VECTOR_NOT_EQUAL:
				writeComparison(instruction, "!=");

			case LOGICAL_NOT:
				writeEach(instruction, "-1 - #");
			case LOGICAL_AND:
				helpers.add("bits");
				writeEach(instruction, "pb_and($, #)", true);
			case LOGICAL_OR:
				helpers.add("bits");
				writeEach(instruction, "pb_or($, #)", true);
			case LOGICAL_XOR:
				helpers.add("bits");
				writeEach(instruction, "pb_xor($, #)", true);

			case SAMPLE_NEAREST:
				writeSample(instruction, "nearest");
			case SAMPLE_LINEAR:
				writeSample(instruction, "linear");

			case LOAD:
				if (channels.length > 0) line(getTarget(instruction) + " = " + repeat(getLiteral(instruction), channels.length, instruction.isInt) + ";");

			case SELECT:
				var target = getFirst(instruction);
				line("if (" + readChannel(source, 0) + " == 1) " + target + " = " + readChannel(instruction.sources[1], 0) + ";");
				line("else " + target + " = " + readChannel(instruction.sources[2], 0) + ";");

			case IF:
				line("if (" + readChannel(source, 0) + " != 0)");
				open();
			case ELSE:
				close();
				line("else");
				open();
			case END_IF:
				close();

			case FLOAT_TO_BOOL:
				helpers.add("toBits");
				writeEach(instruction, "pb_toBits(#)", true);
			case BOOL_TO_FLOAT, BOOL_TO_INT:
				// The whole number 1 is put into the register as it is, which is this number
				writeEach(instruction, "(# != 0 ? 1.401298464324817e-45 : 0.0)", true);
			case INT_TO_BOOL:
				writeEach(instruction, "#");

			case BOOL_ANY:
				writeAll(instruction, "pb_or");
			case BOOL_ALL:
				writeAll(instruction, "pb_and");

			default:
		}
	}

	// In `expression`, $ is what the register holds and # what the source does
	private function writeEach(instruction:Instruction, expression:String, isScalar:Bool = false):Void
	{
		var source = instruction.sources[0];
		var channels = instruction.channels;
		var usesMask = (instruction.opcode : Int) < 0x37;

		if (instruction.matrixSize > 0 && usesMask)
		{
			var size = instruction.matrixSize;
			var letters = "." + CHANNELS.substr(0, size == 2 ? 4 : size);

			// A matrix of two rows fits into one register
			for (i in 0...(size == 2 ? 1 : size))
			{
				var target = getRegister(instruction.register + i, instruction.isInt) + letters;
				writeAssignment(target, target, getRegister(source.register + i, source.isInt) + letters, expression);
			}
		}
		else if (channels.length == 0) {}
		else if (isScalar || seesItself(instruction))
		{
			for (i in 0...channels.length)
			{
				var target = getRegister(instruction.register, instruction.isInt) + "." + letter(channels[i]);
				writeAssignment(target, target, readChannel(source, i), expression);
			}
		}
		else
		{
			var target = getTarget(instruction);
			writeAssignment(target, target, read(source, channels.length), expression);
		}
	}

	private inline function writeAssignment(target:String, first:String, second:String, expression:String):Void
	{
		line(target + " = " + StringTools.replace(StringTools.replace(expression, "$", first), "#", second) + ";");
	}

	// Whether a channel is read after it was written
	private function seesItself(instruction:Instruction):Bool
	{
		var source = instruction.sources[0];
		if (source.register != instruction.register || source.isInt != instruction.isInt) return false;

		for (i in 1...instruction.channels.length)
		{
			for (j in 0...i)
			{
				if (instruction.channels[j] == source.getChannel(i)) return true;
			}
		}

		return false;
	}

	private function writeMatrixProduct(instruction:Instruction):Void
	{
		var size = instruction.matrixSize;
		line("{");
		depth++;
		line("mat" + size + " pb_matrix = " + getMatrix(instruction.register, size) + " * " + getMatrix(instruction.sources[0].register, size) + ";");

		if (size == 2)
		{
			line(getRegister(instruction.register, false) + " = vec4(pb_matrix[0], pb_matrix[1]);");
		}
		else
		{
			for (i in 0...size)
			{
				line(getRegister(instruction.register + i, false) + "." + CHANNELS.substr(0, size) + " = pb_matrix[" + i + "];");
			}
		}

		close();
	}

	private function writeNormalize(instruction:Instruction):Void
	{
		var source = instruction.sources[0];
		var count = instruction.matrixSize > 0 ? instruction.size : instruction.channels.length;
		// With the bits of a matrix the mask may have other channels than there are numbers
		var length = "length(" + read(source, count) + ")";

		if (count == instruction.channels.length && !seesItself(instruction))
		{
			line(getTarget(instruction) + " = " + read(source, count) + " / " + length + ";");
			return;
		}

		line("{");
		depth++;
		line("float pb_length = " + length + ";");

		for (i in 0...count)
		{
			line(getRegister(instruction.register, false) + "." + letter(instruction.getChannel(i)) + " = " + readChannel(source, i) + " / pb_length;");
		}

		close();
	}

	// The first channel holds the sum while it grows, where the channels after it see it
	private function writeSum(instruction:Instruction, name:String):Void
	{
		var source = instruction.sources[0];
		var first = getFirst(instruction);

		if (!seesItself(instruction))
		{
			line(first + " = " + name + "(" + getTarget(instruction) + ", " + read(source, instruction.channels.length) + ");");
			return;
		}

		for (i in 0...instruction.channels.length)
		{
			var a = getRegister(instruction.register, false) + "." + letter(instruction.channels[i]);
			var b = readChannel(source, i);
			var product = name == "dot" ? a + " * " + b : "(" + a + " - " + b + ") * (" + a + " - " + b + ")";
			line(first + (i == 0 ? " = " : " += ") + product + ";");
		}

		if (name == "distance") line(first + " = sqrt(" + first + ");");
	}

	private function writeEqual(instruction:Instruction):Void
	{
		var source = instruction.sources[0];
		var isEqual = instruction.opcode == Opcode.EQUAL;
		var condition;

		if (instruction.matrixSize > 0)
		{
			// The players leave the answer as it was
			if (!isEqual) return;

			var size = instruction.matrixSize;
			var letters = "." + CHANNELS.substr(0, size == 2 ? 4 : size);
			condition = [
				for (i in 0...(size == 2 ? 1 : size))
					getRegister(instruction.register + i, false) + letters + " == " + getRegister(source.register + i, false) + letters
			].join(" && ");
		}
		else
		{
// Each channel is compared with the first one of the source
			var count = instruction.channels.length;
			var first = readChannel(source, 0);
			if (count > 1) first = (source.isInt ? "ivec" : "vec") + count + "(" + first + ")";
			condition = getTarget(instruction) + " == " + first;
		}

		line(getRegister(0, true) + ".x = " + condition + (isEqual ? " ? 1 : 0;" : " ? 0 : 1;"));
	}

	private function writeComparison(instruction:Instruction, operation:String):Void
	{
		var source = instruction.sources[0];

		for (i in 0...instruction.channels.length)
		{
			var first = getRegister(instruction.register, instruction.isInt) + "." + letter(instruction.channels[i]);
			var second = readChannel(source, i);
			// The first number is put where the answer goes, and is compared with itself if the second was there
			if (source.isInt && source.register == 0 && source.getChannel(i) == i) second = first;
			line(getRegister(0, true) + "." + letter(i) + " = " + first + " " + operation + " " + second + " ? 1 : 0;");
		}
	}

	private function writeAll(instruction:Instruction, name:String):Void
	{
		var expression = readChannel(instruction.sources[0], 0);

		for (i in 1...instruction.channels.length)
		{
			helpers.add("bits");
			expression = name + "(" + expression + ", " + readChannel(instruction.sources[0], i) + ")";
		}

		line(getFirst(instruction) + " = " + expression + ";");
	}

	private function writeSample(instruction:Instruction, name:String):Void
	{
		var index = program.getInput(instruction.texture);
		var channels = instruction.channels;
		if (index == -1 || channels.length == 0) return;

		helpers.add(name);
		var input = program.inputs[index];
		var size = GLSLSource.getSizeName(index);
		var source = instruction.sources[0];
		var place = source.isInt ? "vec2(" + convert(readChannel(source, 0), true, false) + ", " + convert(readChannel(source, 1), true, false)
			+ ")" : read(source, 2);
		var pixel = "pb_" + name + "(" + inputNames[index] + ", " + size + ", "
			+ (index == 0 ? GLSLSource.FILTER_AREA : "vec4(0.0)") + ", " + place + ")";

		if (channels.length <= input.channels)
		{
			line(getTarget(instruction) + " = " + pixel + "." + CHANNELS.substr(0, channels.length) + ";");
			return;
		}

		// A bitmap always has four channels. Numbers have what the program says, and leave the other channels alone.
		line("{");
		depth++;
		line("vec4 pb_pixel = " + pixel + ";");

		for (i in 0...channels.length)
		{
			line((i < input.channels ? "" : "if (" + size + ".z > 0.0) ") + getRegister(instruction.register, false) + "." + letter(channels[i])
				+ " = pb_pixel." + letter(i) + ";");
		}

		close();
	}

	private function getResult():String
	{
		var output = program.output;
		var numbers = [];

		for (i in 0...4)
		{
			if (i >= output.type.length)
			{
				numbers.push(i == 3 ? "1.0" : "0.0");
			}
			else if (output.mask & (8 >> i) == 0)
			{
				numbers.push("0.0");
			}
			else
			{
				numbers.push(convert(getRegister(output.register, output.isInt) + "." + letter(i), output.isInt, false));
			}
		}

		return "vec4(" + numbers.join(", ") + ")";
	}

	// A register keeps the bits of what it is given, whatever kind it is of
	private function convert(value:String, fromInt:Bool, toInt:Bool):String
	{
		if (fromInt == toInt) return value;

		helpers.add(toInt ? "toBits" : "fromBits");
		return (toInt ? "pb_toBits(" : "pb_fromBits(") + value + ")";
	}

	private function getLiteral(instruction:Instruction):String
	{
		var number = instruction.number;

		if (instruction.isInt) return Std.string(Std.int(number));

		if (Math.isNaN(number))
		{
			helpers.add("zero");
			return "(pb_zero / pb_zero)";
		}

		if (!Math.isFinite(number))
		{
			helpers.add("zero");
			return number > 0 ? "(1.0 / pb_zero)" : "(-1.0 / pb_zero)";
		}

		var text = Std.string(number);
		return text.indexOf(".") == -1 && text.indexOf("e") == -1 ? text + ".0" : text;
	}

	private static function repeat(value:String, count:Int, isInt:Bool):String
	{
		return count == 1 ? value : (isInt ? "ivec" : "vec") + count + "(" + value + ")";
	}

	private function getTarget(instruction:Instruction):String
	{
		return getRegister(instruction.register, instruction.isInt) + "." + [for (channel in instruction.channels) letter(channel)].join("");
	}

	private function getFirst(instruction:Instruction):String
	{
		return getRegister(instruction.register, instruction.isInt) + "." + letter(instruction.getChannel(0));
	}

	private function read(operand:Operand, count:Int):String
	{
		return getRegister(operand.register, operand.isInt) + "." + [for (i in 0...count) letter(operand.getChannel(i))].join("");
	}

	private function readChannel(operand:Operand, index:Int):String
	{
		return getRegister(operand.register, operand.isInt) + "." + letter(operand.getChannel(index));
	}

	private function getMatrix(register:Int, size:Int):String
	{
		if (size == 2) return "mat2(" + getRegister(register, false) + ")";

		return "mat" + size + "(" + [for (i in 0...size) getRegister(register + i, false) + (size == 3 ? ".xyz" : "")].join(", ") + ")";
	}

	private function getRegister(index:Int, isInt:Bool):String
	{
		var name = (isInt ? "pb_i" : "pb_f") + index;

		if (!registers.exists(name))
		{
			registers.set(name, isInt);
			registerNames.push(name);
		}

		return name;
	}

	private static function getTypeName(type:ValueType):String
	{
		return switch (type)
		{
			case FLOAT: "float";
			case FLOAT2: "vec2";
			case FLOAT3: "vec3";
			case FLOAT4: "vec4";
			case FLOAT2X2: "mat2";
			case FLOAT3X3: "mat3";
			case FLOAT4X4: "mat4";
			case INT: "int";
			case INT2: "ivec2";
			case INT3: "ivec3";
			case INT4: "ivec4";
			case BOOL: "bool";
			case BOOL2: "bvec2";
			case BOOL3: "bvec3";
			case BOOL4: "bvec4";
			default: null;
		}
	}

	private static function getMaskChannel(mask:Int, index:Int):Int
	{
		for (i in 0...4)
		{
			if (mask & (8 >> i) != 0 && index-- == 0) return i;
		}

		return 0;
	}

	private static inline function letter(channel:Int):String
	{
		return CHANNELS.charAt(channel);
	}

	private function open():Void
	{
		line("{");
		depth++;
	}

	private function close():Void
	{
		depth--;
		line("}");
	}

	private function line(text:String):Void
	{
		// More would only make the source of a strange program longer than it is
		for (i in 0...(depth < 8 ? depth : 8)) body.add("\t");
		body.add(text);
		body.add("\n");
	}

	// Colors are multiplied by their alpha, so none is above it, and what is no number is black
	private static inline var END:String = "
	if (openfl_HasNumbers)
	{
		gl_FragColor = pb_result;
		return;
	}

	if (openfl_FilterArea.z > 0.0 && (pb_place.x + openfl_FilterArea.x > openfl_FilterArea.z || pb_place.y + openfl_FilterArea.y > openfl_FilterArea.w))
	{
		gl_FragColor = vec4(0.0);
		return;
	}

	float pb_alpha = pb_result.w > 0.0 ? min(pb_result.w, 1.0) : 0.0;
	vec3 pb_color;
	pb_color.x = pb_result.x > 0.0 ? min(pb_result.x, pb_alpha) : 0.0;
	pb_color.y = pb_result.y > 0.0 ? min(pb_result.y, pb_alpha) : 0.0;
	pb_color.z = pb_result.z > 0.0 ? min(pb_result.z, pb_alpha) : 0.0;

	if (openfl_HasColorTransform && pb_alpha > 0.0)
	{
		vec4 pb_changed = vec4(pb_color / pb_alpha, pb_alpha);
		pb_changed = clamp(openfl_ColorOffsetv + pb_changed * vec4(openfl_ColorMultiplierv.xyz, openfl_Alphav), 0.0, 1.0);
		gl_FragColor = vec4(pb_changed.xyz * pb_changed.w, pb_changed.w);
	}
	else
	{
		gl_FragColor = vec4(pb_color, pb_alpha) * openfl_Alphav;
	}
}
";
}
