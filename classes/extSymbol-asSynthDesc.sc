/*
extSymbol-asSynthDesc : Symbol.asSynthDesc

The SynthDesc registered under this name in the default SynthDescLib, or nil.

	\default.asSynthDesc;              // a SynthDesc
	\default.asSynthDesc.controlNames; // its controls
*/
+ Symbol {
	asSynthDesc {
		^SynthDescLib.default[this]
	}
}
