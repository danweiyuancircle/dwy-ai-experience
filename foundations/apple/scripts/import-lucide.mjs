// 从 EUI 已安装的 Lucide 包提取矢量路径，Apple 运行时无需 Node 或网络。
import { copyFileSync, mkdirSync, readFileSync, writeFileSync } from "node:fs";
import { fileURLToPath } from "node:url";

const source = fileURLToPath(new URL("../../web/eui/node_modules/lucide-vue-next/", import.meta.url));
const icons = fileURLToPath(new URL("../packages/Icons/", import.meta.url));
const catalog = icons + "Lucide.xcassets/";
const info = { author: "xcode", version: 1 };
const names = process.argv.slice(2);
if (!names.length) throw Error("Usage: node import-lucide.mjs check folder ...");
for (const name of names) {
    if (!/^[a-z0-9]+(-[a-z0-9]+)*$/.test(name)) throw Error(name);
    const js = readFileSync(source + "dist/esm/icons/" + name + ".js", "utf8");
    const data = js.match(/createLucideIcon\("[^"]+", (\[.*\])\);/s);
    if (!data) throw Error("Expected a Lucide icon definition: " + name);
    const nodes = JSON.parse(data[1].replace(/(\w+):\s*/g, '"$1": '));
    const paths = nodes.map(([tag, {key, ...attributes}]) => {
        const attrs = Object.entries(attributes).map(([k,v]) => `${k}="${v}"`).join(" ");
        return `  <${tag} ${attrs}/>`;
    });
    const dir = catalog + "lucide-" + name + ".imageset/";
    mkdirSync(dir, {recursive:true});
    writeFileSync(dir + name + ".svg", [
        '<svg xmlns="http://www.w3.org/2000/svg" width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="#000000" stroke-width="2" stroke-linecap="round" stroke-linejoin="round">',
        ...paths, "</svg>", ""
    ].join("\n"));
    writeFileSync(dir + "Contents.json", JSON.stringify({
        images: [{filename: name + ".svg", idiom: "universal"}], info,
        properties: {"preserves-vector-representation":true, "template-rendering-intent":"template"}
    }, null, 2) + "\n");
}
writeFileSync(catalog + "Contents.json", JSON.stringify({info}, null, 2) + "\n");
copyFileSync(source + "LICENSE", icons + "Lucide-LICENSE.txt");
