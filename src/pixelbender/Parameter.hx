package pixelbender;

/**
	A parameter of a program, its result, or the place of a pixel in the result.
**/
class Parameter
{
	/**
		The value that a program starts with, or `null`.
	**/
	public var defaultValue(get, never):Array<Float>;

	public var isInt(default, null):Bool;

	/**
		The channels of the register that it uses: 8 for red, 4 for green, 2 for
		blue and 1 for alpha.
	**/
	public var mask(default, null):Int;

	public var metadata(default, null):Array<Metadata>;
	public var name(default, null):String;
	public var register(default, null):Int;
	public var type(default, null):ValueType;

	public function new(name:String, type:ValueType, register:Int, isInt:Bool, mask:Int)
	{
		this.name = name;
		this.type = type;
		this.register = register;
		this.isInt = isInt;
		this.mask = mask;

		metadata = [];
	}

	private function get_defaultValue():Array<Float>
	{
		var value = null;

		for (item in metadata)
		{
			// A string is no value, and the last of several counts
			if (item.name == "defaultValue") value = item.numbers;
		}

		return value;
	}
}
