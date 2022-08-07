
use shadow::create_shadow;

// enum testing_lol {
//     hello, 
//     there
// }

#[create_shadow ( Output = "test" ) ]
#[allow(dead_code)]
fn test_fn(t: &mut String) {
    println!("{}", t);
}

