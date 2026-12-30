package pixelbender;

/**
	The first byte of each instruction.
**/
#if (haxe_ver >= 4.0) enum #else @:enum #end abstract Opcode(Int) from Int to Int
{
	public var NOP = 0x00;
	public var ADD = 0x01;
	public var SUBTRACT = 0x02;
	public var MULTIPLY = 0x03;
	public var RECIPROCAL = 0x04;
	public var DIVIDE = 0x05;
	public var ATAN2 = 0x06;
	public var POW = 0x07;
	public var MOD = 0x08;
	public var MIN = 0x09;
	public var MAX = 0x0A;
	public var STEP = 0x0B;
	public var SIN = 0x0C;
	public var COS = 0x0D;
	public var TAN = 0x0E;
	public var ASIN = 0x0F;
	public var ACOS = 0x10;
	public var ATAN = 0x11;
	public var EXP = 0x12;
	public var EXP2 = 0x13;
	public var LOG = 0x14;
	public var LOG2 = 0x15;
	public var SQRT = 0x16;
	public var RSQRT = 0x17;
	public var ABS = 0x18;
	public var SIGN = 0x19;
	public var FLOOR = 0x1A;
	public var CEIL = 0x1B;
	public var FRACT = 0x1C;
	public var MOVE = 0x1D;
	public var FLOAT_TO_INT = 0x1E;
	public var INT_TO_FLOAT = 0x1F;
	public var MATRIX_MATRIX_MULTIPLY = 0x20;
	public var VECTOR_MATRIX_MULTIPLY = 0x21;
	public var MATRIX_VECTOR_MULTIPLY = 0x22;
	public var NORMALIZE = 0x23;
	public var LENGTH = 0x24;
	public var DISTANCE = 0x25;
	public var DOT_PRODUCT = 0x26;
	public var CROSS_PRODUCT = 0x27;
	public var EQUAL = 0x28;
	public var NOT_EQUAL = 0x29;
	public var LESS_THAN = 0x2A;
	public var LESS_THAN_EQUAL = 0x2B;
	public var LOGICAL_NOT = 0x2C;
	public var LOGICAL_AND = 0x2D;
	public var LOGICAL_OR = 0x2E;
	public var LOGICAL_XOR = 0x2F;
	public var SAMPLE_NEAREST = 0x30;
	public var SAMPLE_LINEAR = 0x31;
	public var LOAD = 0x32;
	public var SELECT = 0x33;
	public var IF = 0x34;
	public var ELSE = 0x35;
	public var END_IF = 0x36;
	public var FLOAT_TO_BOOL = 0x37;
	public var BOOL_TO_FLOAT = 0x38;
	public var INT_TO_BOOL = 0x39;
	public var BOOL_TO_INT = 0x3A;
	public var VECTOR_EQUAL = 0x3B;
	public var VECTOR_NOT_EQUAL = 0x3C;
	public var BOOL_ANY = 0x3D;
	public var BOOL_ALL = 0x3E;

	// What comes before the instructions, though it may stand among them
	public var KERNEL_METADATA = 0xA0;
	public var PARAMETER = 0xA1;
	public var PARAMETER_METADATA = 0xA2;
	public var TEXTURE = 0xA3;
	public var NAME = 0xA4;
	public var VERSION = 0xA5;
}
