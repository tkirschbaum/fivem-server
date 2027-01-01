'use strict';

const fs = require('node:fs');
const path = require('node:path');
const { spawnSync } = require('node:child_process');
const root = path.resolve(__dirname, '..');
const wasmPackage = process.argv[2] ? path.resolve(process.argv[2]) : 'wasmoon';
const { LuaFactory } = require(wasmPackage);

function files(directory) {
    return fs.readdirSync(directory, { withFileTypes: true })
        .flatMap(item => item.isDirectory() ? files(path.join(directory, item.name)) : path.join(directory, item.name));
}

async function main() {
    const lua = await new LuaFactory().createEngine();
    try {
        const resource = files(root);
        const luaFiles = resource.filter(file => file.endsWith('.lua'));
        const javascript = resource.filter(file => file.endsWith('.js') || file.endsWith('.cjs'));
        for (const file of luaFiles) {
            lua.global.set('inputSource', fs.readFileSync(file, 'utf8'));
            lua.global.set('inputName', file);
            await lua.doString('assert(load(inputSource, inputName))');
        }
        for (const file of javascript) {
            const result = spawnSync(process.execPath, ['--check', file], { encoding: 'utf8' });
            if (result.status !== 0) throw new Error(result.stderr || String(result.error));
        }
        const serverOrder = [
            'tests/fixture.lua', 'config/general.lua', 'config/rules.lua', 'server/database.lua', 'server/security.lua',
            'server/members.lua', 'server/progression.lua', 'server/economy.lua', 'server/garage.lua',
            'server/diplomacy.lua', 'server/missions.lua', 'server/territories.lua', 'server/main.lua', 'tests/cases.lua',
        ];
        for (const file of serverOrder) await lua.doString(fs.readFileSync(path.join(root, file), 'utf8'));
        const manifest = fs.readFileSync(path.join(root, 'fxmanifest.lua'), 'utf8');
        for (const match of manifest.matchAll(/'((?:config|bridge|server|client|web)\/[^']+)'/g)) {
            if (!fs.existsSync(path.join(root, match[1]))) throw new Error('Missing manifest file ' + match[1]);
        }
        console.log(`Lua 5.4 syntax: ${luaFiles.length}, JavaScript syntax: ${javascript.length}, manifest paths verified`);
    } finally {
        lua.global.close();
    }
}

main().catch(error => {
    console.error(error);
    process.exitCode = 1;
});
