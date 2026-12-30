package pixelbender;

/**
	A picture that a program reads.
**/
class Input
{
	public var channels(default, null):Int;
	public var index(default, null):Int;
	public var name(default, null):String;

	public function new(name:String, index:Int, channels:Int)
	{
		this.name = name;
		this.index = index;
		this.channels = channels;
	}
}
