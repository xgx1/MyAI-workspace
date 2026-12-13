use std::env;
use std::fs;
use std::path::Path;

fn main() {
    // 1) 打印当前目录
    let cwd = env::current_dir().expect("无法获取当前目录");
    println!("当前目录: {}", cwd.display());

    // 2) 在 .scratch/rsptc-prod-check 下写 hello.txt
    let dir = Path::new(".scratch/rsptc-prod-check");
    fs::create_dir_all(dir).expect("创建目录失败");
    println!("目录已就绪: {}", fs::canonicalize(dir).unwrap().display());

    let file = dir.join("hello.txt");
    fs::write(&file, "ok").expect("写入文件失败");
    println!("已写入: {}", file.display());

    // 3) 读回并打印
    let content = fs::read_to_string(&file).expect("读取文件失败");
    println!("读回内容: {:?}", content);
    println!("长度: {} 字节", content.len());
}
