package pixelbender;

/**
	The GLSL that does what a program does, for OpenGL, OpenGL ES 2 and WebGL 1.

	It takes the attributes and uniforms that OpenFL gives a shader. The names
	that a program brings are kept where GLSL can have them, and all that is
	added here starts with `pb_`.
**/
class GLSLSource
{
	/**
		The name of the uniform that is `true` while the result goes to numbers
		instead of colors.
	**/
	public static inline var NUMBERS:String = "openfl_HasNumbers";

	/**
		The name of the uniform that says, while a filter is drawn, where its
		picture starts in the texture and how much of that is drawn to. It is
		all 0 at other times.
	**/
	public static inline var FILTER_AREA:String = "openfl_FilterArea";

	public var fragment(default, null):String;

	/**
		The name of the sampler of each of the program's inputs.
	**/
	public var inputNames(default, null):Array<String>;

	/**
		The name of the uniform of each of the program's parameters.
	**/
	public var parameterNames(default, null):Array<String>;

	public var vertex(default, null):String;

	/**
		The uniform that has the size of an input: its width and height, then 1
		divided by those of its texture.
	**/
	public static inline function getSizeName(index:Int):String
	{
		return "pb_size" + index;
	}

	public function new(program:Program)
	{
		var names = new GLSLNames();
		inputNames = names.choose([for (input in program.inputs) input.name], "pb_input");
		parameterNames = names.choose([for (parameter in program.parameters) parameter.name], "pb_parameter");

		vertex = VERTEX;
		fragment = new GLSLWriter(program, inputNames, parameterNames).write();
	}

	// A fill without a picture gives no size, and its place is where it is drawn
	private static inline var VERTEX:String = "#ifdef GL_ES
precision highp float;
#endif

attribute float openfl_Alpha;
attribute vec4 openfl_ColorMultiplier;
attribute vec4 openfl_ColorOffset;
attribute vec4 openfl_Position;
attribute vec2 openfl_TextureCoord;

uniform vec4 openfl_FilterArea;
uniform mat4 openfl_Matrix;
uniform bool openfl_HasColorTransform;
uniform vec2 openfl_TextureSize;

varying float openfl_Alphav;
varying vec4 openfl_ColorMultiplierv;
varying vec4 openfl_ColorOffsetv;
varying vec2 pb_place;

void main(void)
{
	openfl_Alphav = openfl_Alpha;
	openfl_ColorMultiplierv = vec4(1.0);
	openfl_ColorOffsetv = vec4(0.0);

	if (openfl_HasColorTransform)
	{
		openfl_ColorMultiplierv = openfl_ColorMultiplier;
		openfl_ColorOffsetv = openfl_ColorOffset / 255.0;
	}

	pb_place = openfl_TextureSize.x > 0.0 ? openfl_TextureCoord * openfl_TextureSize - openfl_FilterArea.xy : openfl_Position.xy;
	gl_Position = openfl_Matrix * openfl_Position;
}
";
}
