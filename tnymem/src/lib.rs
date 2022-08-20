mod app_router;


pub use app_router::AppRouter;

#[cfg(test)]
mod tests {
    #[test]
    fn it_works() {
        let result = 2 + 2;
        assert_eq!(result, 4);
    }
}

// #[derive(Debug)]
// struct CredentialsProvider;

// impl ProvideCredentials for CredentialsProvider {
//     fn provide_credentials<'a>(&'a self) -> aws_types::credentials::future::ProvideCredentials<'a>
//     where
//         Self: 'a {
//            Ok(Credentials::from_keys(
//             AWS_ACCESS_KEY_ID,
//             AWS_SECRET_ACCESS_KEY,
//             None,
//         ))
//     }
    // fn provide_credentials(&self) -> Result<Credentials, CredentialsError> {
    //     Ok(Credentials::from_keys(
    //         AWS_ACCESS_KEY_ID,
    //         AWS_SECRET_ACCESS_KEY,
    //         None,
    //     ))
    // }
// }