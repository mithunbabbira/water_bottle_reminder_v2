"""Minimal stdio MCP client for kicad-mcp-pro. Usage:
  python mcp_client.py <profile> <mode> list
  python mcp_client.py <profile> <mode> call <tool> '<json args>' [outfile]
"""
import asyncio, json, os, sys
from mcp import ClientSession, StdioServerParameters
from mcp.client.stdio import stdio_client

PROJ = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
UVX = "/Users/nc23896-mithun/.local/bin/uvx"

async def main():
    profile, mode, action = sys.argv[1:4]
    env = dict(os.environ)
    env.update(KICAD_MCP_PROJECT_DIR=PROJ,
               KICAD_MCP_PROJECT_FILE=os.path.join(PROJ, "bottle_2up.kicad_pro"),
               KICAD_MCP_PCB_FILE=os.path.join(PROJ, "bottle_2up.kicad_pcb"),
               KICAD_MCP_SCH_FILE=os.path.join(PROJ, "bottle_2up.kicad_sch"),
               KICAD_MCP_KICAD_CLI="/Applications/KiCad/KiCad.app/Contents/MacOS/kicad-cli",
               KICAD_MCP_OUTPUT_DIR=os.path.join(PROJ, "mcp_check", "out"))
    params = StdioServerParameters(command=UVX, args=["kicad-mcp-pro==4.26.2", "serve", "--transport", "stdio",
                                   "--project-dir", PROJ, "--profile", profile, "--mode", mode], env=env)
    async with stdio_client(params) as (r, w):
        async with ClientSession(r, w) as s:
            info = await s.initialize()
            if action == "list":
                print("SERVER", *(lambda si:(si.name, si.version))(getattr(info,"server_info",None) or getattr(info,"serverInfo")))
                tools = (await s.list_tools()).tools
                print("NTOOLS", len(tools))
                for t in tools:
                    print(t.name, "|", (t.description or "").split("\n")[0][:110], "|", json.dumps((getattr(t,"input_schema",None) or getattr(t,"inputSchema",{}) or {}).get("properties", {}))[:200])
            else:
                tool = sys.argv[4]; args = json.loads(sys.argv[5]) if len(sys.argv) > 5 else {}
                res = await s.call_tool(tool, args)
                out = "\n".join(getattr(c, "text", str(c)) for c in res.content)
                sc = getattr(res,"structured_content",None) or getattr(res,"structuredContent",None)
                if sc and not out:
                    out = json.dumps(sc, indent=1)
                txt = f"### {tool} {json.dumps(args)} isError={(getattr(res,"is_error",None) if hasattr(res,"is_error") else res.isError)}\n{out}\n"
                if len(sys.argv) > 6:
                    open(sys.argv[6], "w").write(txt)
                print(txt[:6000])
asyncio.run(main())
