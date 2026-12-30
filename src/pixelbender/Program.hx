package pixelbender;

import haxe.io.Bytes;

/**
	A Pixel Bender program, as its byte code (a .pbj file) says it.
**/
@:allow(pixelbender.ProgramReader)
class Program
{
	/**
		The most ifs in each other that are run.
	**/
	public static inline var MAX_DEPTH:Int = 500;

	public var code(default, null):Array<Instruction>;

	/**
		The parameters that get the place of each pixel: `_OutCoord`.
	**/
	public var coordinates(default, null):Array<Parameter>;

	/**
		The most ifs that are in each other.
	**/
	public var depth(default, null):Int;

	/**
		The pictures it reads, in the order of the byte code.
	**/
	public var inputs(default, null):Array<Input>;

	public var metadata(default, null):Array<Metadata>;

	/**
		The name of the kernel, or `null`.
	**/
	public var name(default, null):String;

	public var output(default, null):Parameter;

	/**
		The parameters that a program is given, without `coordinates` and
		`output`.
	**/
	public var parameters(default, null):Array<Parameter>;

	// Where each index is in `inputs`
	private var places:Map<Int, Int>;

	/**
		Reads byte code, and throws a `ProgramError` where Adobe's players throw
		an error.
	**/
	public static function read(bytes:Bytes):Program
	{
		return new ProgramReader(bytes).read();
	}

	private function new()
	{
		code = [];
		coordinates = [];
		depth = 0;
		inputs = [];
		metadata = [];
		parameters = [];
		places = new Map();
	}

	/**
		Which of `inputs` instructions read by this index, or -1. Where two have
		the same index, the last one counts.
	**/
	public function getInput(index:Int):Int
	{
		return places.exists(index) ? places.get(index) : -1;
	}

	/**
		Whether it can be run. The players refuse one that reads an input it does
		not have. One with more ifs in each other than any compiler gives is
		refused here only, as it could end the graphics driver.
	**/
	public function canRun():Bool
	{
		if (depth > MAX_DEPTH) return false;

		for (instruction in code)
		{
			switch (instruction.opcode)
			{
				case SAMPLE_NEAREST, SAMPLE_LINEAR:
					if (getInput(instruction.texture) == -1) return false;

				default:
			}
		}

		return true;
	}
}
