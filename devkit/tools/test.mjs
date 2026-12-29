// Use a real Luau VM for compilation & logic tests. Never executes place code
// against a live experience. Roblox-only APIs need the separate Studio pass.
import { LuauState } from 'luau-web';
import { readFileSync, readdirSync, existsSync } from 'node:fs';
import { fileURLToPath } from 'node:url';

process.chdir(fileURLToPath(new URL('../', import.meta.url)));
const vm = await LuauState.createAsync({ print: console.log, warn: console.warn });
let count = 0;
const testFiles = [];
const modules = [];
const code = path => readFileSync(path + '.lua', 'utf8');
for (const base of ['plugin', 'runtime', 'bootstrap', '../src', 'tests/helpers', 'tests']) {
  if (!existsSync(base)) continue;
  for (const file of readdirSync(base).sort()) {
    if (!file.endsWith('.lua')) continue;
    const path = base + '/' + file.slice(0, -4);
    vm.loadstring(code(path), '@' + path + '.lua', true);
    ++count;
    if (base === 'tests') {
      if (!process.argv[2] || file.startsWith(process.argv[2])) testFiles.push(path);
    } else if (base !== 'bootstrap') modules.push(path);
  }
}
console.log('Compiled ' + count + ' scripts and modules');
if (!testFiles.length) throw Error('No test files found');
const harness = `
local root, mods, cache = {}, {}, {}
local function loadModule(key)
    if cache[key] == nil then
        local fn = assert(mods[key], "Unknown module " .. tostring(key))
        cache[key] = fn(loadModule)
    end
    return cache[key]
end
local function folder(key)
    if not root[key] then root[key] = {Parent=root} end
    return root[key]
end
` + modules.map(path => {
  const [group, name] = path.replace('../src/', 'src/').replace('tests/helpers/', 'helpers/').split('/');
  return `folder("${group}").${name} = "${group}/${name}"
mods["${group}/${name}"] = function(require)
    local script = {Parent=folder("${group}"), Name="${name}"}
${code(path)}
end\n`;
}).join('\n') + '\nfolder("runtime").HorrorKit = folder("src")\nfolder("runtime").Flashlight = folder("src").Flashlight\n';
for (const path of testFiles) {
  const source = harness + '\nlocal run = (function()\n' + code(path) + '\nend)()\nrun(loadModule)\nreturn true';
  try {
    const [ok] = await vm.loadstring(source, '@' + path, true)();
    if (!ok) throw Error('Missing completion');
    console.log('PASS ' + path);
  } catch (e) {
    const l = Number(e.message.match(/:(\d+):/)?.[1]);
    if (l) console.error(source.split('\n').slice(l-3,l+2).join('\n'));
    throw e;
  }
}
vm.destroy();
