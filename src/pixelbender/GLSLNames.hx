package pixelbender;

/**
	Finds names that GLSL can have.
**/
class GLSLNames
{
	// Keywords, reserved words, types and functions of GLSL 1.10 through 4.60 and of GLSL ES 1.00 through 3.20,
	// without those that have a digit, as each of these is left out below
	private static inline var TAKEN:String = "active asm atomic attribute bool break buffer bvec case cast centroid class coherent common const"
		+ " continue default demote discard do double else enum extern external false filter fixed flat float for goto half highp hvec if image"
		+ " in inline inout input int interface invariant isampler isubpass itexture layout long lowp main mat mediump namespace noinline"
		+ " noperspective out output packed partition patch precise precision public readonly resource restrict return row_major sample sampler"
		+ " shared short sizeof smooth static struct subpass subroutine superp switch template texture this true typedef uint uniform union"
		+ " unsigned using usampler usubpass utexture uvec varying vec void volatile while writeonly"
		+ " abs acos acosh all any asin asinh atan atanh barrier ceil clamp cos cosh cross degrees determinant dFdx dFdy distance dot equal exp"
		+ " faceforward floor fma fract frexp ftransform fwidth greaterThan greaterThanEqual interpolateAtCentroid interpolateAtOffset"
		+ " interpolateAtSample inverse inversesqrt isinf isnan ldexp length lessThan lessThanEqual log matrixCompMult max min mix mod modf noise"
		+ " normalize not notEqual outerProduct pow radians reflect refract round roundEven sign sin sinh smoothstep sqrt step tan tanh texelFetch"
		+ " textureGather textureGrad textureLod textureProj textureSize transpose trunc bitmap";

	// "vec2", "texture2DLod", "sampler2D", "dFdxFine", "floatBitsToInt", "imageLoad" and their like
	private static var FAMILIES:EReg = ~/^(gl_|webgl_|_webgl_|openfl_|pb_|[biudh]?vec[0-9]|d?mat[0-9]|[iu]?(sampler|texture|image|subpass|subpassInput)([0-9A-Z].*)?$|shadow[0-9]|noise[0-9]|exp2|log2|[iu]?fvec|fvec|atomic|memoryBarrier|groupMemory|pack[A-Z]|unpack[A-Z]|float[0-9BM]|int[0-9B]|uint[0-9B]|half[0-9]|double[0-9]|dFd|fwidth|bitfield|bitCount|find[LM]SB|[iu]mulExtended|uaddCarry|usubBorrow)/;

	private var taken:Map<String, Bool>;

	public function new()
	{
		taken = new Map();

		for (word in TAKEN.split(" "))
		{
			taken.set(word, true);
		}
	}

	/**
		A name for each of these, its own if that can be. Of several with the
		same name the last one has it, as nothing can reach the others.
	**/
	public function choose(names:Array<String>, prefix:String):Array<String>
	{
		var chosen = [for (i in 0...names.length) prefix + i];
		var i = names.length;

		while (i-- > 0)
		{
			if (!canHave(names[i])) continue;
			taken.set(names[i], true);
			chosen[i] = names[i];
		}

		return chosen;
	}

	private function canHave(name:String):Bool
	{
		return name.length <= 200
			&& ~/^[A-Za-z_][A-Za-z0-9_]*$/.match(name)
			&& name.indexOf("__") == -1
			&& !FAMILIES.match(name)
			&& !taken.exists(name);
	}
}
