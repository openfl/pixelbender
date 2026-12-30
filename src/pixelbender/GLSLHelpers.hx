package pixelbender;

/**
	The functions that a fragment shader needs beside those of GLSL. Only what
	is asked for gets into the source.
**/
class GLSLHelpers
{
	private var names:Array<String>;
	private var source:StringBuf;

	public function new()
	{
		names = [];
		source = new StringBuf();
	}

	public function add(name:String):Void
	{
		if (names.indexOf(name) != -1) return;
		names.push(name);

		switch (name)
		{
			case "atan2":
				source.add(ATAN2);
			case "bits":
				source.add(BITS);
			case "divide":
				source.add(DIVIDE);
			case "even":
				source.add(EVEN);
			case "fromBits":
				source.add(FROM_BITS);
			case "linear":
				add("pixel");
				source.add(LINEAR);
			case "mod":
				source.add(MOD);
			case "nearest":
				add("pixel");
				source.add(NEAREST);
			case "pixel":
				add("even");
				source.add(PIXEL);
				source.add(PLACE);
			case "pow":
				source.add(POW);
			case "round":
				add("even");
				source.add(ROUND);
			case "toBits":
				source.add(TO_BITS);
			case "zero":
				// It is never set, so it is 0. GLSL has no other way to say what 1 divided by 0 is.
				source.add("uniform  float pb_zero;\n\n");
			default:
		}
	}

	public function getSource():String
	{
		return source.toString();
	}

	// GLSL leaves open what the angle at the center is, and what drivers have for this is off by up to 0.00007. The numbers
	// are those of the polynomial of this length whose largest error from 0 to 1 is the smallest.
	private static inline var ATAN2:String = "float pb_atan2(float y, float x)
{
	float a = abs(y);
	float b = abs(x);
	float part = a > b ? b / a : a / b;
	float square = part * part;
	float angle = part * (0.999999985 + square * (-0.333330733 + square * (0.199926194 + square * (-0.142036447 + square * (0.106409347
		+ square * (-0.0750429554 + square * (0.0426915272 + square * (-0.0160686319 + square * 0.00284988993))))))));
	if (a == b) angle = a == 0.0 ? 0.0 : 0.7853981633974483;
	if (a > b) angle = 1.5707963267948966 - angle;
	if (x < 0.0 || (x == 0.0 && 1.0 / x < 0.0)) angle = 3.141592653589793 - angle;
	return y < 0.0 || (y == 0.0 && 1.0 / y < 0.0) ? -angle : angle;
}

";

	// Whole numbers have no operators for this before GLSL 1.30 and GLSL ES 3.00. Most are answers, 0 or 1.
	private static inline var BITS:String = "int pb_combine(int a, int b, int both, int one)
{
	int result = 0;
	int place = 1;

	for (int i = 0; i < 31; i++)
	{
		int nextA = a / 2;
		if (nextA * 2 > a) nextA--;
		int nextB = b / 2;
		if (nextB * 2 > b) nextB--;
		int sum = a - nextA * 2 + b - nextB * 2;
		if (sum == 2) result += both * place;
		if (sum == 1) result += one * place;
		place *= 2;
		a = nextA;
		b = nextB;
	}

	int sum = (a < 0 ? 1 : 0) + (b < 0 ? 1 : 0);
	if ((sum == 2 && both == 1) || (sum == 1 && one == 1)) result = result - 2147483647 - 1;
	return result;
}

bool pb_isAnswer(int a, int b)
{
	return a >= 0 && a <= 1 && b >= 0 && b <= 1;
}

int pb_and(int a, int b)
{
	return pb_isAnswer(a, b) ? a * b : pb_combine(a, b, 1, 0);
}

int pb_or(int a, int b)
{
	return pb_isAnswer(a, b) ? a + b - a * b : pb_combine(a, b, 1, 1);
}

int pb_xor(int a, int b)
{
	return pb_isAnswer(a, b) ? a + b - 2 * a * b : pb_combine(a, b, 0, 1);
}

";

	// Both of these end Adobe's player, and could end the driver of a graphics processor
	private static inline var DIVIDE:String = "int pb_divide(int a, int b)
{
	if (b == 0) return 0;
	if (b == -1) return -a;
	return a / b;
}

";

	private static inline var EVEN:String = "float pb_even(float x)
{
	float below = floor(x);
	float rest = x - below;
	if (rest > 0.5) return below + 1.0;
	if (rest == 0.5) return below + mod(below, 2.0);
	return below;
}

";

	private static inline var FROM_BITS:String = "float pb_fromBits(int bits)
{
	float factor = 1.0;

	if (bits < 0)
	{
		factor = -1.0;
		bits = bits + 2147483647 + 1;
	}

	int exponent = bits / 8388608;
	float fraction = float(bits - exponent * 8388608);
	if (exponent == 0) return factor * fraction * 1.401298464324817e-45;
	return factor * (8388608.0 + fraction) * exp2(float(exponent) - 150.0);
}

";

	private static inline var TO_BITS:String = "int pb_toBits(float x)
{
	int first = 0;
	if (x < 0.0 || (x == 0.0 && 1.0 / x < 0.0)) first = -2147483647 - 1;
	x = abs(x);
	if (x == 0.0) return first;

	if (x <= 3.4028234663852886e38)
	{
		float exponent = clamp(floor(log2(x)), -126.0, 127.0);
		// In two steps, as 1 divided by the largest power has no place in a float
		float part = x * exp2(-floor(exponent * 0.5)) * exp2(floor(exponent * 0.5) - exponent);
		if (part >= 2.0)
		{
			part *= 0.5;
			exponent += 1.0;
		}
		if (part < 1.0)
		{
			if (exponent <= -126.0) return first + int(part * 8388608.0);
			part *= 2.0;
			exponent -= 1.0;
		}
		return first + int(exponent + 127.0) * 8388608 + int((part - 1.0) * 8388608.0);
	}

	return first + (x > 3.4028234663852886e38 ? 2139095040 : 2143289344);
}

";

	// Where the divisor goes into the number a hair less often than a whole number of times, the quotient is rounded up
	// to that. So the product is worked out to the last digit, from halves that a float has room for, and shows it.
	private static inline var MOD:String = "float pb_mod(float x, float y)
{
	float count = floor(x / y);
	float product = count * y;
	float rest = x - product;

	if (abs(count) < 16777216.0 && abs(y) < 1.0e34)
	{
		float countHigh = count * 4097.0;
		countHigh = countHigh - (countHigh - count);
		float countLow = count - countHigh;
		float high = y * 4097.0;
		high = high - (high - y);
		float low = y - high;
		rest -= ((countHigh * high - product) + countHigh * low + countLow * high) + countLow * low;
		if (y > 0.0 ? rest < 0.0 : rest > 0.0) rest += y;
	}

	return rest;
}

";

	// The one of GLSL knows nothing below 0, and nothing at 0 either
	private static inline var POW:String = "float pb_pow(float x, float y)
{
	if (y == 0.0) return 1.0;
	if (x > 0.0) return pow(x, y);
	if (x == 0.0) return y > 0.0 ? 0.0 : 1.0 / abs(x);
	float result = pow(-x, y);
	if (floor(y) != y) return sqrt(x);
	return mod(y, 2.0) == 0.0 ? result : -result;
}

";

	private static inline var ROUND:String = "int pb_round(float x)
{
	if (!(abs(x) < 2147483648.0)) return -2147483647 - 1;
	return int(pb_even(x));
}

";

	// The players take the pixels at the edge for those beyond it, but there is nothing around the picture of a filter.
	// The third number of the size is below 0 for a texture of numbers.
	private static inline var PIXEL:String = "vec4 pb_pixel(sampler2D image, vec4 size, vec4 area, vec2 place)
{
	place += area.xy;
	vec2 inside = clamp(place, vec2(0.0), size.xy - 1.0);
	if (area.z > 0.0 && inside != place) return vec4(0.0);
	return texture2D(image, (inside + 0.5) * abs(size.zw));
}

";

	// The players go to the nearest of 256 steps in a pixel. Places that are too far away for that are at the first pixel.
	private static inline var PLACE:String = "vec2 pb_steps(vec2 place, float middle)
{
	return vec2(abs(place.x - middle) < 8388608.0 ? pb_even(place.x * 256.0) - middle * 256.0 : 0.0,
		abs(place.y - middle) < 8388608.0 ? pb_even(place.y * 256.0) - middle * 256.0 : 0.0);
}

";

	private static inline var NEAREST:String = "vec4 pb_nearest(sampler2D image, vec4 size, vec4 area, vec2 place)
{
	return pb_pixel(image, size, area, floor(pb_steps(place, 0.0) / 256.0));
}

";

	// Colors stay whole numbers up to 255, and what is over is cut off after each of the two steps
	private static inline var LINEAR:String = "vec4 pb_linear(sampler2D image, vec4 size, vec4 area, vec2 place)
{
	place = pb_steps(place, 0.5) / 256.0;
	vec2 first = floor(place);
	vec2 rest = place - first;
	vec4 top = pb_pixel(image, size, area, first) * (1.0 - rest.x) + pb_pixel(image, size, area, first + vec2(1.0, 0.0)) * rest.x;
	vec4 bottom = pb_pixel(image, size, area, first + vec2(0.0, 1.0)) * (1.0 - rest.x) + pb_pixel(image, size, area, first + 1.0) * rest.x;
	if (size.z < 0.0) return top * (1.0 - rest.y) + bottom * rest.y;
	top = floor(top * 255.0 + 0.001953125);
	bottom = floor(bottom * 255.0 + 0.001953125);
	return floor(top * (1.0 - rest.y) + bottom * rest.y + 0.001953125) / 255.0;
}

";
}
