package pixelbender;

/**
	The register that an instruction reads, and which of its channels.
**/
class Operand
{
	public var isInt(default, null):Bool;
	public var register(default, null):Int;

	/**
		Two bits for each channel, the first in the highest: 0 for red through 3
		for alpha.
	**/
	public var swizzle(default, null):Int;

	public function new(register:Int, isInt:Bool, swizzle:Int)
	{
		this.register = register;
		this.isInt = isInt;
		this.swizzle = swizzle;
	}

	public inline function getChannel(index:Int):Int
	{
		return (swizzle >> (6 - index * 2)) & 3;
	}
}
