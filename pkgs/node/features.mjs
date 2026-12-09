// The features of WebAssembly and the Temporal API that a static node
// has with no flag.
//
//   node features.mjs [ABSENT...]
//
// Each line: "NAME VALUE". v8 gives process.versions.v8. simd, memory64
// and jspi give "yes" when a module that needs the feature compiles and
// runs with the expected result, else "no" and the error. temporal gives
// "yes" when the global Temporal adds a day to a date and gives the
// offset of a zone from its data (temporal_rs and zoneinfo64 of
// deps/crates). ABSENT: the
// features that the host does not have (features-absent.txt). Exit 0 when
// each feature of ABSENT is "no" and each other feature is "yes", else 1.

const header = [0x00, 0x61, 0x73, 0x6d, 0x01, 0x00, 0x00, 0x00];
const mod = (...sections) => new Uint8Array(header.concat(...sections));

// (func (export "f") (result i32) v128.const i32x4 1 2 3 4 i32x4.extract_lane 0)
const simd = mod(
  [0x01, 0x05, 0x01, 0x60, 0x00, 0x01, 0x7f],
  [0x03, 0x02, 0x01, 0x00],
  [0x07, 0x05, 0x01, 0x01, 0x66, 0x00, 0x00],
  [0x0a, 0x19, 0x01, 0x17, 0x00, 0xfd, 0x0c,
    0x01, 0x00, 0x00, 0x00, 0x02, 0x00, 0x00, 0x00,
    0x03, 0x00, 0x00, 0x00, 0x04, 0x00, 0x00, 0x00,
    0xfd, 0x1b, 0x00, 0x0b],
);

// (memory i64 1) (func (export "f") (result i64) memory.size)
const memory64 = mod(
  [0x01, 0x05, 0x01, 0x60, 0x00, 0x01, 0x7e],
  [0x03, 0x02, 0x01, 0x00],
  [0x05, 0x03, 0x01, 0x04, 0x01],
  [0x07, 0x05, 0x01, 0x01, 0x66, 0x00, 0x00],
  [0x0a, 0x06, 0x01, 0x04, 0x00, 0x3f, 0x00, 0x0b],
);

// (import "env" "s" (func (result i32))) (func (export "f") (result i32) call 0)
const jspi = mod(
  [0x01, 0x05, 0x01, 0x60, 0x00, 0x01, 0x7f],
  [0x02, 0x09, 0x01, 0x03, 0x65, 0x6e, 0x76, 0x01, 0x73, 0x00, 0x00],
  [0x03, 0x02, 0x01, 0x00],
  [0x07, 0x05, 0x01, 0x01, 0x66, 0x00, 0x01],
  [0x0a, 0x06, 0x01, 0x04, 0x00, 0x10, 0x00, 0x0b],
);

const tests = {
  async simd() {
    const { instance } = await WebAssembly.instantiate(simd);
    return instance.exports.f() === 1;
  },
  async memory64() {
    const { instance } = await WebAssembly.instantiate(memory64);
    return instance.exports.f() === 1n;
  },
  async jspi() {
    // The import suspends the module until its promise resolves.
    const s = new WebAssembly.Suspending(async () => {
      await new Promise((resolve) => setTimeout(resolve, 1));
      return 42;
    });
    const { instance } = await WebAssembly.instantiate(jspi, { env: { s } });
    return (await WebAssembly.promising(instance.exports.f)()) === 42;
  },
  async temporal() {
    const day = Temporal.PlainDate.from("2026-12-09").add({ days: 1 }).toString();
    const zone = Temporal.ZonedDateTime.from("2026-07-01T12:00[Europe/Berlin]").offset;
    return day === "2026-12-10" && zone === "+02:00";
  },
};

const absent = process.argv.slice(2);
for (const name of absent) {
  if (!(name in tests)) throw new Error(`no feature ${name}`);
}
console.log(`v8 ${process.versions.v8}`);
let fail = 0;
for (const [name, test] of Object.entries(tests)) {
  let line;
  try {
    line = (await test()) ? "yes" : "no wrong result";
  } catch (e) {
    line = `no ${String(e).split("\n")[0]}`;
  }
  if ((line === "yes") === absent.includes(name)) fail++;
  console.log(`${name} ${line}`);
}
process.exitCode = fail ? 1 : 0;
