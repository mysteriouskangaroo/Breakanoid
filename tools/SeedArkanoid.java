import ghidra.app.script.GhidraScript;
import java.nio.file.Files;
import java.nio.file.Paths;
public class SeedArkanoid extends GhidraScript {
    public void run() throws Exception {
        var mem = currentProgram.getMemory();
        var rom = mem.getBlock(toAddr(0));
        rom.setName("Z80_ROM");
        rom.setWrite(false);
        rom.setExecute(true);
        mem.createUninitializedBlock("WORK",toAddr(0xc000),0x800,false).setWrite(true);
        mem.createUninitializedBlock("IO",toAddr(0xd000),0x19,false).setWrite(true);
        mem.createUninitializedBlock("VIDEO",toAddr(0xe000),0x800,false).setWrite(true);
        mem.createUninitializedBlock("SPRITES_RAM",toAddr(0xe800),0x800,false).setWrite(true);
        int count=0;
        for(String file:getScriptArgs()) for(String line:Files.readAllLines(Paths.get(file))) {
            String[] a=line.split(" ",3);
            int n=Integer.parseInt(a[0],16);
            var where=toAddr(n);
            createLabel(where,a[1],true);
            setPlateComment(where,a[2]);
            if(n<0xc000) {addEntryPoint(where); disassemble(where);}
            count++;
        }
        if(getScriptArgs().length>1) {
            // The variation jumps from 2785 to a conditional gate that
            // rejoins the original at 2788. Split the tail explicitly.
            disassemble(toAddr(0x2788));
            createFunction(toAddr(0x2788),"BonusComparison");
            createFunction(toAddr(0x236f),"BonusPolicy");
        }
        println("Applied Arkanoid anchors "+count);
    }
}
