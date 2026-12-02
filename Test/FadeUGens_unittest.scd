// Tests for FadeUGens.sc: fadeChange / fadeTrig / fadeSteps / fadeChangeFunc / SmoothOut.
//
// Graph-level sections only build SynthDefs (no server). Signal-level sections read one
// non-realtime render (scsynth -N), made on first use and shared by every section, so the
// numbers are sample-exact and no running server is needed. Times are in seconds.
{
	var sampleRate = 48000,
		renderDur = 0.6,
		renderNRT, renderedCache, rendered, at;

	// Render `func` (returning `numOut` channels, written from bus 0) for `dur` seconds;
	// further channels up to `numChans` may be written by the graph itself.
	// Answers an Array of channels, each an Array of samples. Must run in a Routine.
	renderNRT = { |func, dur, numChans|
		var id = UniqueID.next,
			base = PathName.tmp +/+ "szlib_fade_test_%".format(id),
			oscPath = base ++ ".osc",
			wavPath = base ++ ".wav",
			def = SynthDef("szlibFadeTest%".format(id).asSymbol, { Out.ar(0, K2A.ar(func.value)) }),
			options = ServerOptions.new
				.numOutputBusChannels_(numChans)
				.numInputBusChannels_(0)
				.sampleRate_(sampleRate),
			cond = CondVar(),
			exitCode, soundFile, data;

		Score([
			[0, ['/d_recv', def.asBytes]],
			[0, Synth.basicNew(def.name, Server.default, 1000).newMsg]
		]).writeOSCFile(oscPath, 0, dur, TempoClock(1));   // explicit clock: times are seconds

		unixCmd(
			Score.program + "-N" + oscPath.quote + "_" + wavPath.quote
				+ sampleRate + "WAV float" + options.asOptionsString
				+ "> /dev/null 2>&1",
			{ |code| exitCode = code; cond.signalAll },
			// postOutput: false calls the action before scsynth has written the file
			postOutput: true
		);
		cond.waitFor(60, { exitCode.notNil });

		soundFile = SoundFile.openRead(wavPath);
		File.delete(oscPath);
		if (soundFile.isNil) {
			Error("NRT render failed (scsynth exit code %)".format(exitCode)).throw
		};
		data = FloatArray.newClear(soundFile.numFrames * soundFile.numChannels);
		soundFile.readData(data);
		soundFile.close;
		File.delete(wavPath);
		data.clump(numChans).flop.collect(_.as(Array));
	};

	// Channel layout of the shared render.
	rendered = {
		if (renderedCache.isNil) {
			renderedCache = renderNRT.({
				var time = Sweep.kr,
					// a stepped value: 100, then 200 at 0.1, 300 at 0.15 (during the fade), 400 at 0.4
					stepped = 100 + ((time > 0.1) * 100) + ((time > 0.15) * 100) + ((time > 0.4) * 100),
					// a trigger carrying its value: 200 at 0.1, 300 at 0.3, 400 at 0.5
					trigImpulse = Impulse.kr(5, 0.5),
					trigValue = trigImpulse * (100 + (PulseCount.kr(trigImpulse) * 100)),
					square = { |x| x.squared };

				// SmoothOut writes channels 13/14 itself: bus 13 until 0.1, then bus 14
				SmoothOut.ar((time > 0.1) + 13, DC.ar(1), 0.02);

				[
					stepped.fadeChange({ |x| x }, 0.1, LinXFade2),                    // 0
					stepped.fadeChange({ |x| x }, 0.1),                               // 1  (XFade2)
					trigValue.fadeTrig({ |x| x }, 0.05, LinXFade2),                   // 2
				]
				++ stepped.fadeChangeFunc({ |gain, x| gain }, 0.1)                    // 3, 4
				++ [
					2.5.fadeSteps(square, 1, LinXFade2),                              // 5
					DC.kr(1.5).fadeSteps(square, 1, LinXFade2),                       // 6
					DC.kr(2).fadeSteps(square, 1, LinXFade2),                         // 7
					DC.kr(3).fadeSteps(square, 2, LinXFade2),                         // 8
					DC.kr(3.25).fadeSteps(square, 1, { |a, b, fade| fade }),          // 9
					DC.kr(3.25).fadeSteps(square, 1, LinXFade2),                      // 10
					DC.kr(3.25).fadeSteps(square, 1, LinXFade2, 4),                   // 11
					Line.kr(0, 4, 0.5).fadeSteps(square, 1, LinXFade2),               // 12
				].collect(_.unbubble)
			}, renderDur, 15);
		};
		renderedCache
	};

	at = { |channel, seconds| rendered.value[channel][(seconds * sampleRate).asInteger] };

	UnitTest2("szlib FadeUGens", { |test|

		test.section("graph building") {
			test.section("a constant receiver builds no crossfade") {
				var once = test.expectCalls(1, { |x| x * 2 });
				test.equals(5.fadeChange(once), 10, "fadeChange answers func.(value)");
				test.equals([2, 3].fadeChange({ |a, b| a * b }), 6, "an Array of numbers is splatted");
				test.equals(5.fadeChangeFunc({ |gain, value| [gain, value] }), [1, [5]],
					"fadeChangeFunc answers ONE result, gain 1, value as an Array");
			};

			test.section("func is evaluated twice for a UGen receiver") {
				var twice = test.expectCalls(2, { |x| SinOsc.ar(x) });
				SynthDef(\szlibFadeTwice, { Out.ar(0, \freq.kr(440).fadeChange(twice)) });
			};

			test.section("fadeChange splats an Array receiver into separate args") {
				var argCounts = List();
				SynthDef(\szlibFadeSplat, {
					Out.ar(0, [\a.kr(1), \b.kr(2)].fadeChange({ |...args|
						argCounts.add(args.size);
						SinOsc.ar(args[0]) * args[1]
					}))
				});
				test.equals(argCounts.asArray, [2, 2], "both copies get 2 args");
			};

			test.section("the crossfader runs at the rate func returns") {
				var result;
				SynthDef(\szlibFadeRate, {
					result = \freq.kr(440).fadeChange({ |f| SinOsc.ar(f) });
					Out.ar(0, result)
				});
				test.checkIsKindOf(result, XFade2, "default fadeClass is XFade2");
				test.equals(result.rate, \audio, "audio func -> audio crossfade");
			};

			test.section("fadeChangeFunc answers both results for a UGen receiver") {
				var result, valueClasses = List();
				SynthDef(\szlibFadeFuncPair, {
					result = \bus.kr(0).fadeChangeFunc({ |gain, value|
						valueClasses.add(value.class);
						DC.ar(1) * gain
					});
					Out.ar(0, result.sum)
				});
				test.equals(result.size, 2, "a pair");
				test.equals(valueClasses.asArray, [Array, Array], "value arrives as an Array");
			};

			test.section("fadeSteps passes one Array of grid values") {
				var argShapes = List();
				SynthDef(\szlibFadeStepsArgs, {
					Out.ar(0, \x.kr(0).fadeSteps({ |...args|
						argShapes.add([args.size, args[0].class, args[0].size]);
						SinOsc.ar(args[0])
					}))
				});
				test.equals(argShapes.asArray, [[1, Array, 1], [1, Array, 1]],
					"one arg per call, a 1-element Array for a single UGen");
			};
		};

		test.section("fadeChange") {
			test.section("holds the starting value") {
				test.approxEquals(at.(0, 0.0), 100, 1e-3, "at the first sample");
				test.approxEquals(at.(0, 0.09), 100, 1e-3, "until the first change");
			};

			test.section("crossfades over fadeTime, monotonically") {
				var fade = rendered.value[0].copyRange((0.1 * sampleRate).asInteger, (0.25 * sampleRate).asInteger);
				var mid = at.(0, 0.15);
				test.assert(mid > 110 and: { mid < 190 }, "halfway through the fade: % is between".format(mid));
				test.isTrue(fade.differentiate.drop(1).every(_ >= -1e-3), "never moves backwards");
				test.approxEquals(at.(0, 0.25), 200, 1e-3, "settled on the new value");
			};

			test.section("a change during a fade is ignored until the next change") {
				test.approxEquals(at.(0, 0.35), 200, 1e-3, "input is 300, output stays at 200");
				test.approxEquals(at.(0, 0.55), 400, 1e-3, "the next change is followed");
			};

			test.section("the default XFade2 is equal-power") {
				var peak = rendered.value[1].copyRange((0.1 * sampleRate).asInteger, (0.25 * sampleRate).asInteger).maxItem;
				test.assert(peak > 201, "100 -> 200 overshoots mid-fade (peak %)".format(peak));
				test.approxEquals(at.(1, 0.25), 200, 1e-3, "and settles on the new value");
			};
		};

		test.section("fadeTrig") {
			test.approxEquals(at.(2, 0.05), 0, 1e-6, "func sees 0 before the first trigger");
			test.approxEquals(at.(2, 0.2), 200, 1e-3, "fades to the value carried by the trigger");
			test.assert(at.(2, 0.125).inclusivelyBetween(10, 190), "mid-fade value is in between");
			test.approxEquals(at.(2, 0.45), 300, 1e-3, "and to the next one");
		};

		test.section("fadeChangeFunc") {
			var gainA = rendered.value[3], gainB = rendered.value[4];
			test.assert((gainA + gainB - 1).abs.maxItem < 1e-4, "the two gains always sum to 1");
			test.arrayApproxEquals([gainA, gainB].flop[(0.05 * sampleRate).asInteger], [0, 1], 1e-4,
				"after the start, the second copy is active");
			test.arrayApproxEquals([gainA, gainB].flop[(0.25 * sampleRate).asInteger], [1, 0], 1e-4,
				"after a change, the other copy is active");
		};

		test.section("fadeSteps") {
			test.section("blends the function's values at the neighbouring grid points") {
				test.approxEquals(at.(5, 0.01), 6.5, 1e-4, "2.5 -> halfway between 2^2 and 3^2 (a number receiver)");
				test.approxEquals(at.(6, 0.01), 2.5, 1e-4, "1.5 -> halfway between 1 and 4");
				test.approxEquals(at.(7, 0.01), 4, 1e-4, "on a grid point: exactly func.(2)");
				test.approxEquals(at.(8, 0.01), 10, 1e-4, "stepSize 2: 3 is halfway between func.(2) and func.(4)");
				test.approxEquals(at.(10, 0.01), 10.75, 1e-4, "3.25 -> a quarter of the way from 9 to 16");
			};

			test.section("a Function fadeClass gets the crossfade position") {
				test.approxEquals(at.(9, 0.01), 0.5, 1e-4, "3.25 sits at fade 0.5 of its -1..1 crossfade");
			};

			test.section("warp shapes the crossfade") {
				var warped = at.(11, 0.01);
				test.assert(warped.inclusivelyBetween(9, 16) and: { (warped - 10.75).abs > 0.5 },
					"curve 4 moves the blend off the linear 10.75 (got %)".format(warped));
			};

			test.section("a sweep across many steps is continuous") {
				var sweep = rendered.value[12].copyRange(0, (0.5 * sampleRate).asInteger);
				test.assert(sweep.differentiate.drop(1).abs.maxItem < 0.01, "no jump between samples");
				test.approxEquals(at.(12, 0.25), 4, 0.1, "passes func.(2) halfway through");
			};
		};

		test.section("SmoothOut") {
			var busA = rendered.value[13], busB = rendered.value[14];
			test.arrayApproxEquals([at.(13, 0.09), at.(14, 0.09)], [1, 0], 1e-4, "on the first bus");
			test.arrayApproxEquals([at.(13, 0.15), at.(14, 0.15)], [0, 1], 1e-4, "moved to the second bus");
			test.assert(at.(13, 0.11).inclusivelyBetween(0.05, 0.95), "mid-fade the signal is on both buses");
			test.assert((busA + busB - 1).abs.maxItem < 1e-4, "the two buses always sum to the signal");
		};

	}).runOrAdd;
}.value;
