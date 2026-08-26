/*
extAssertChannels : Object.assertChannels

A defensive shape check for signals / arrays. Given the expected dimensions
as arguments, throws if the receiver's shape does not match exactly. Returns
the receiver unchanged on success, so it can be used inline in a signal chain.

	sig.assertChannels(2);        // sig must be a 2-channel array
	sig.assertChannels(6, 1);     // sig must be a 6x1 array
	SinOsc.ar(440).assertChannels(1); // a single (mono) channel -- .asArray.shape is [1]

Note: the check is against `this.asArray.shape`, so a bare number is shape [1],
not []. Use `assertChannels(1)` to assert a single channel.
*/
+ Object {
	assertChannels {
		|...args|
		var shape = this.asArray.shape;
		if (shape != args) {
			Exception("Expected array of shape % (array is %)".format(args, shape)).throw;
		};
		// return the receiver so this can be dropped inline in a chain
	}
}
