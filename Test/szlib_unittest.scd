UnitTest2("szlib", { |test|

	test.section("Function.partialApplication") {
		var f = { |a, b, c| [a, b, c] };

		test.section("binds named args, forwards the rest by keyword") {
			var g = f.partialApplication(a: 1, c: 3);
			test.equals(g.(b: 2), [1, 2, 3], "bound values are threaded in");
		};

		test.section("remaining args can be passed positionally") {
			var g = f.partialApplication(a: 1, c: 3);
			test.equals(g.(20), [1, 20, 3], "single unbound arg fills positionally");
		};

		test.section("unbound args keep original defaults") {
			var h = { |a = 10, b = 20| a + b };
			var g = h.partialApplication(b: 5);
			test.equals(g.value, 15, "a falls back to its default of 10");
		};

		test.section("binding all args yields a nullary function") {
			var g = f.partialApplication(a: 1, b: 2, c: 3);
			test.equals(g.value, [1, 2, 3], "fully-applied function needs no args");
		};
	};

	test.section("Object.assertChannels") {
		test.section("passes when shape matches") {
			test.noError({ [1, 2].assertChannels(2) }, "2-element array is shape [2]");
			test.noError({ [[1], [2]].assertChannels(2, 1) }, "nested array matches [2, 1]");
		};

		test.section("a bare number is shape [1]") {
			test.noError({ 5.assertChannels(1) }, "scalar as a mono channel matches [1]");
		};

		test.section("throws when shape does not match") {
			test.throws({ [1, 2, 3].assertChannels(2) }, Exception, "wrong length throws");
			test.throws({ 5.assertChannels(2) }, Exception, "scalar is not shape [2]");
		};

		test.section("returns the receiver on success") {
			var sig = [10, 20];
			test.identical(sig.assertChannels(2), sig, "receiver is passed through");
		};
	};

}).runOrAdd;
