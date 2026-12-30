package pixelbender.display;

#if (openfl && !flash)
import haxe.io.Bytes;
import openfl.display.Shader;
import openfl.display.ShaderData;
import openfl.display.ShaderParameter;
import openfl.errors.ArgumentError;
import openfl.errors.EOFError;
import openfl.errors.TypeError;
import openfl.utils.ByteArray;
import pixelbender.GLSLSource;
import pixelbender.Metadata;
import pixelbender.Parameter;
import pixelbender.Program;
import pixelbender.ProgramError;

/**
	Gives OpenFL's `Shader` the program that its `byteCode` is. It registers by
	itself: a project only has to use the library.
**/
@:access(openfl.display.Shader)
@:access(openfl.display.ShaderInput)
@:access(openfl.display.ShaderParameter)
@:keep
class ShaderLoader
{
	private static function __init__():Void
	{
		Shader.__byteCodeLoader = load;
	}

	/**
		Reads the byte code and gives the shader its source and its data, or
		throws the error that Adobe's players throw and leaves it as it was.
	**/
	public static function load(shader:Shader, code:ByteArray):Void
	{
		if (code == null) throw new TypeError("Error #2007: Parameter byteCode must be non-null.", 2007);

		var bytes = Bytes.alloc(code.length);

		for (i in 0...bytes.length)
		{
			bytes.set(i, code[i]);
		}

		var program:Program;

		try
		{
			program = Program.read(bytes);
		}
		catch (error:ProgramError)
		{
			if (error.id == ProgramError.END_OF_FILE) throw new EOFError("Error #2030: End of file was encountered.", 2030);
			throw new ArgumentError("Error #2004: One of the parameters is invalid.", 2004);
		}

		apply(shader, program);
	}

	private static function apply(shader:Shader, program:Program):Void
	{
		var source = new GLSLSource(program);
		shader.__data = new ShaderData(null);
		shader.__glVertexSource = source.vertex;
		shader.__glFragmentSource = source.fragment;
		shader.__glSourceDirty = true;
		shader.__init();
		shader.__resultChannels = program.canRun() ? program.output.type.length : 0;

		for (parameter in shader.__paramBool) parameter.__isFilled = true;
		for (parameter in shader.__paramFloat) parameter.__isFilled = true;
		for (parameter in shader.__paramInt) parameter.__isFilled = true;

		// They are in the order of the source, which is that of the program
		for (i in 0...program.inputs.length)
		{
			var input = shader.__inputBitmapData[i];
			input.channels = program.inputs[i].channels;
			input.__sizeName = GLSLSource.getSizeName(i);
		}

		// A filter gives its picture to the first one, and a fill finds its own there
		if (program.inputs.length > 0) shader.__bitmap = shader.__inputBitmapData[0];

		shader.__data = createData(program, source, shader.__data);
	}

	// What comes later in the byte code has the name, and only what says something about the program can take it from
	// something of another kind
	private static function createData(program:Program, source:GLSLSource, uniforms:ShaderData):ShaderData
	{
		var data = new ShaderData(null);

		for (i in 0...program.inputs.length)
		{
			setField(data, program.inputs[i].name, Reflect.field(uniforms, source.inputNames[i]));
		}

		for (i in 0...program.parameters.length)
		{
			var parameter = program.parameters[i];
			var target:Dynamic = Reflect.field(uniforms, source.parameterNames[i]);
			// GLSL has no uniform for a type that isn't one
			if (target == null) continue;

			setValue(target, parameter);

			#if (js || neko)
			// On other targets only a class's own fields can be set
			for (item in parameter.metadata)
			{
				if (!StringTools.startsWith(item.name, "__") && !isOwn(item.name) && Reflect.field(ShaderParameter, item.name) == null)
				{
					if (Type.getInstanceFields(Type.getClass(target)).indexOf(item.name) == -1) Reflect.setField(target, item.name, getValue(item, true));
				}
			}
			#end

			setField(data, parameter.name, target);
		}

		for (item in program.metadata)
		{
			setField(data, item.name, getValue(item, false));
		}

		if (program.name != null) setField(data, "name", program.name);

		return data;
	}

	private static inline function isOwn(name:String):Bool
	{
		return name == "index" || name == "name" || name == "type" || name == "value";
	}

	private static function setField(data:ShaderData, name:String, value:Dynamic):Void
	{
		// In JavaScript this is no field like the others
		if (name != "__proto__") Reflect.setField(data, name, value);
	}

	private static function setValue(target:Dynamic, parameter:Parameter):Void
	{
		var numbers = parameter.defaultValue;
		if (numbers == null) return;

		if (parameter.type.isBool())
		{
			(target : ShaderParameter<Bool>).value = [for (number in numbers) number != 0];
		}
		else if (parameter.type.isInt())
		{
			(target : ShaderParameter<Int>).value = [for (number in numbers) toInt(number)];
		}
		else
		{
			(target : ShaderParameter<Float>).value = numbers.copy();
		}
	}

	private static function getValue(item:Metadata, isArray:Bool):Dynamic
	{
		if (item.text != null) return item.text;

		if (item.type.isFloat())
		{
			if (!isArray && item.numbers.length == 1) return item.numbers[0];
			return item.numbers.copy();
		}

		if (!isArray && item.numbers.length == 1) return Std.int(item.numbers[0]);
		return [for (number in item.numbers) Std.int(number)];
	}

	private static function toInt(number:Float):Int
	{
		return number > -2147483648.0 && number < 2147483648.0 ? Std.int(number) : -2147483647 - 1;
	}
}
#end
