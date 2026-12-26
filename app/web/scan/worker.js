'use strict';

// Reads bar codes away from the page, so that the picture of the camera does
// not stutter. Gets a frame, answers with the codes in it.
//
// The library is zxing-wasm 3.1.9, `dist/iife/reader/index.js` and
// `dist/reader/zxing_reader.wasm` of its npm package. Both files have to be
// from the same version.

importScripts('zxing_reader.js');

// By default the library loads its other half from a CDN.
ZXingWASM.prepareZXingModule({
  overrides: {locateFile: (file) => new URL(file, location.href).href},
  fireImmediately: true,
}).catch((error) => setTimeout(() => { throw error; }));

const options = {
  formats: ['Code128', 'Code39', 'ITF', 'EAN13', 'QRCode', 'DataMatrix'],
  tryInvert: false,
};

onmessage = async ({data: {pixels, width, height}}) => {
  const image = {data: new Uint8ClampedArray(pixels), width, height};
  const codes = await ZXingWASM.readBarcodes(image, options);
  postMessage(codes.map(({text, format}) => ({text, format})));
};
