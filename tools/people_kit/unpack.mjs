// node unpack.mjs <from> <to> : the .glb files of Mesh2Motion without the compression Godot cannot read
// fetch.py runs it, beside the packages it imports.
import fs from 'fs';
import path from 'path';
import { NodeIO } from '@gltf-transform/core';
import { ALL_EXTENSIONS } from '@gltf-transform/extensions';
import { MeshoptDecoder } from 'meshoptimizer';

const [from, to] = process.argv.slice(2);
await MeshoptDecoder.ready;
const io = new NodeIO().registerExtensions(ALL_EXTENSIONS)
	.registerDependencies({ 'meshopt.decoder': MeshoptDecoder });
fs.mkdirSync(to, { recursive: true });
for (const file of fs.readdirSync(from).filter((name) => name.endsWith('.glb'))) {
	const document = await io.read(path.join(from, file));
	for (const extension of document.getRoot().listExtensionsUsed()) {
		if (/meshopt|quantization/.test(extension.extensionName)) extension.dispose();
	}
	await io.write(path.join(to, file), document);
}
