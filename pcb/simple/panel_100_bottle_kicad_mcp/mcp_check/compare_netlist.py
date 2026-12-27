import re, sys, json
def parse(p):
    s=open(p).read()
    nets={}
    for m in re.finditer(r'\(net \(code "?\d+"?\) \(name "([^"]*)"\)(.*?)\n\s*\)(?=\s*\(net |\s*\)\s*\)\s*$)', s, re.S):
        pass
    # robust: split on '(net (code'
    parts=re.split(r'\(net\s+\(code',s.split('(nets',1)[1])[1:]
    for p_ in parts:
        name=re.search(r'\(name "([^"]*)"\)',p_).group(1)
        nodes=sorted((r,pn,(pf or '')) for r,pn,pf in re.findall(r'\(node\s+\(ref "([^"]+)"\)\s+\(pin "([^"]+)"\)(?:\s+\(pinfunction "([^"]*)"\))?',p_))
        nets[name]=nodes
    return nets
new=parse("out/netlist.net"); old=parse("../../panel_100_bottle/outputs/bottle_2up.net")
print("nets new/old:",len(new),len(old))
diff=[k for k in set(new)|set(old) if new.get(k)!=old.get(k)]
print("netlist differences vs existing outputs/bottle_2up.net:",diff or "NONE")
def pins(net): return {f"{r}:{p}({f})" for r,p,f in new.get(net,[])}
rows=[]
for side,suf,J1,J2,J3,J6,D1,D2,D3,BZ,Q,Rr,Rg,Rb,Rw,Rbz,Rbe,Rpd in [("A","_A","J101","J102","J103","J106","D101","D102","D103","BZ101","Q101","R101","R102","R103","R104","R106","R107","R105"),("B","_B","J201","J202","J203","J206","D201","D202","D203","BZ201","Q201","R201","R202","R203","R204","R206","R207","R205")]:
    def chk(desc,net,must):
        got={f"{r}:{p}" for r,p,f in new.get("/"+net+suf,[])}
        ok=set(must)<=got
        rows.append((side,desc,net+suf,"MATCH" if ok else "MISMATCH",", ".join(sorted(pins("/"+net+suf)))))
    chk("HX711 DT = GPIO32 (DevKit left pin 6)","IO32_HX_DT",[f"{J1}:6",f"{J3}:2"])
    chk("HX711 SCK = GPIO33 (left pin 7)","IO33_HX_SCK",[f"{J1}:7",f"{J3}:3"])
    chk("White LED GPIO25 -> R -> LED anode","IO25_LED_W",[f"{J1}:8",f"{Rw}:1"])
    chk("White LED anode","LED_W_A",[f"{Rw}:2",f"{D2}:2"])
    chk("White LED cathode to GND (HIGH=on)","GND",[f"{D2}:1"])
    chk("Buzzer GPIO26 -> 1k base resistor","IO26_BUZ",[f"{J1}:9",f"{Rbz}:1"])
    chk("NPN base node (1k + 10k pulldown)","Q_B",[f"{Q}:2",f"{Rbz}:2",f"{Rbe}:1"])
    chk("NPN emitter + 10k to GND","GND",[f"{Q}:1",f"{Rbe}:2"])
    chk("Buzzer - / collector / 1N4148 anode","BUZ_N",[f"{BZ}:2",f"{Q}:3",f"{D3}:2"])
    chk("Buzzer + and 1N4148 cathode on 5V (VIN, left pin 15)","5V",[f"{BZ}:1",f"{D3}:1",f"{J1}:15"])
    chk("RGB R GPIO27 -> R","IO27_RGB_R",[f"{J1}:10",f"{Rr}:1"])
    chk("RGB R cathode","RGB_RK",[f"{Rr}:2",f"{D1}:1"])
    chk("RGB G GPIO14 -> R","IO14_RGB_G",[f"{J1}:11",f"{Rg}:1"])
    chk("RGB G cathode","RGB_GK",[f"{Rg}:2",f"{D1}:3"])
    chk("RGB B GPIO12 -> R (+10k DNP pulldown)","IO12_RGB_B",[f"{J1}:12",f"{Rb}:1"])
    chk("RGB B cathode","RGB_BK",[f"{Rb}:2",f"{D1}:4"])
    chk("RGB common anode pin 2 on 3V3 (right pin 15)","3V3",[f"{D1}:2",f"{J2}:15"])
    chk("Spare header 5V","5V",[f"{J6}:1"])
    chk("Spare header GND","GND",[f"{J6}:2",f"{J1}:14",f"{J2}:14"])
    chk("HX711 header power/GND","3V3",[f"{J3}:4"])
for r in rows: print(" | ".join(r))
print("MISMATCHES:",sum(r[3]=="MISMATCH" for r in rows),"of",len(rows))
