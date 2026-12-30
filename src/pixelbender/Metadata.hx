package pixelbender;

/**
	Something that a program says about itself or about one of its parameters.
**/
class Metadata
{
	public var name(default, null):String;
	public var type(default, null):ValueType;

	/**
		The numbers, or `null` for a string. Whole numbers and booleans are from
		0 through 65535, as they are in the byte code.
	**/
	public var numbers(default, null):Array<Float>;

	/**
		The string, or `null` for numbers.
	**/
	public var text(default, null):String;

	public function new(name:String, type:ValueType, numbers:Array<Float>, text:String)
	{
		this.name = name;
		this.type = type;
		this.numbers = numbers;
		this.text = text;
	}
}
