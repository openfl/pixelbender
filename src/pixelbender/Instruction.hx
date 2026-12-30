package pixelbender;

/**
	One instruction of a program.
**/
class Instruction
{
	/**
		The channels of `register` that it writes, in their order.
	**/
	public var channels(default, null):Array<Int>;

	public var isInt(default, null):Bool;

	/**
		The number of rows and columns, where it is about matrices, or 0.
	**/
	public var matrixSize(default, null):Int;

	/**
		The number that `LOAD` writes, a whole one if the register is one of
		whole numbers.
	**/
	public var number(default, null):Float;

	public var opcode(default, null):Opcode;

	/**
		The register that it writes, which most instructions read first.
	**/
	public var register(default, null):Int;

	/**
		How many numbers it says it is about. The instructions that only some
		players know don't go by it.
	**/
	public var size(default, null):Int;

	/**
		What it reads: one register for most, none for some. `SELECT` has the
		condition, then what is taken when it is met and when it is not.
	**/
	public var sources(default, null):Array<Operand>;

	/**
		The index of the picture that is read.
	**/
	public var texture(default, null):Int;

	public function new(opcode:Opcode, register:Int = 0, isInt:Bool = false, mask:Int = 0, sources:Array<Operand> = null, number:Float = 0,
			texture:Int = 0)
	{
		this.opcode = opcode;
		this.register = register;
		this.isInt = isInt;
		this.sources = sources != null ? sources : [];
		this.number = number;
		this.texture = texture;

		channels = [];

		for (i in 0...4)
		{
			if (mask & (0x80 >> i) != 0) channels.push(i);
		}

		var matrix = (mask >> 2) & 3;
		matrixSize = matrix == 0 ? 0 : matrix + 1;
		size = (mask & 3) + 1;
	}

	/**
		The channel that number `index` of the result goes to. A mask with fewer
		channels leaves the others for red.
	**/
	public inline function getChannel(index:Int):Int
	{
		return index < channels.length ? channels[index] : 0;
	}
}
