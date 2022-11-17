const Config = {
    Kratos: {
        authBaseAddress: 'http://127.0.0.1:4433',
        startRegisterEP: '/self-service/registration/browser',
        startLoginEP: '/self-service/login/browser',
        startLogoutEP: '/self-service/logout/browser',
        whoAmIEP: '/sessions/whoami',
    },
    Backend: {
        address: 'http://127.0.0.1:5678',
    },
};

export default Config;
