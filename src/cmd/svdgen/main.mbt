///|
fn main {
  let args = @env.args()
  let slice : ArrayView[String] = if args.length() > 1 { args[1:] } else { [] }
  match (@svd.svdgen_cli_spec().parse(slice) catch { _ => return }) {
    @mooncli.Outcome::Help(txt) => println(txt)
    @mooncli.Outcome::Version(v) => println(v)
    @mooncli.Outcome::Complete(items) =>
      for item in items {
        println(item)
      }
    @mooncli.Outcome::Run(res) => {
      let inp = res.get_string("input").unwrap_or("")
      println("svdgen input=\{inp}")
    }
  }
}
