package pixelbender;

/**
	Why byte code is refused, with the number of the error that Adobe's players
	give.
**/
class ProgramError
{
	/**
		"End of file was encountered."
	**/
	public static inline var END_OF_FILE:Int = 2030;

	/**
		"One of the parameters is invalid."
	**/
	public static inline var INVALID:Int = 2004;

	public var id(default, null):Int;
	public var message(default, null):String;

	/**
		The byte that reading had come to.
	**/
	public var position(default, null):Int;

	public function new(id:Int, message:String, position:Int = 0)
	{
		this.id = id;
		this.message = message;
		this.position = position;
	}

	public function toString():String
	{
		return message + " (byte " + position + ", error #" + id + ")";
	}
}
