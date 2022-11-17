import { useEffect, useState } from 'react';
import { useForm } from 'react-hook-form';
import Input from '../components/Input';
import { z } from 'zod';
import { zodResolver } from '@hookform/resolvers/zod';
import Button from '../components/Button';
import { Title } from '../components/Text';
import {
    ParseKratosFlowError,
    ShouldGetNewFlow,
    StartFlow,
    SubmitLogin,
    SubmitRegistration,
} from '../Authentication/AuthHelper';
import { FlowResponse, LoginFormData, RegisterFormData } from '../Authentication/AuthTypes';
import { toast } from 'react-toastify';
import { useAuthContext } from '../hooks/useAuth';

type FormMode = 'login' | 'register';

/**
 * If there is no user logged in, this component will be rendered instead
 * It's purpose is to render the Login or Sign Up/Register page appropriately
 */
export function PreLogin() {
    const [mode, setMode] = useState<FormMode>('login');

    return (
        <div className="flex flex-col items-center justify-center h-screen w-full">
            <div className="border-2 p-5 rounded-lg m-auto">
                {mode === 'login' && (
                    <>
                        <LoginForm />
                        <a className="pt-2 inline-block" onClick={() => setMode('register')}>
                            Create account instead?
                        </a>
                    </>
                )}
                {mode === 'register' && (
                    <>
                        <RegisterForm />
                        <a className="pt-2 inline-block" onClick={() => setMode('login')}>
                            Already have an account?
                        </a>
                    </>
                )}
            </div>
        </div>
    );
}

const LoginSchemaData = z.object({
    username: z.string().min(5),
    password: z.string().min(8),
});

/** The login form component. Contains all logic needed to actually login */
function LoginForm() {
    const {
        register,
        handleSubmit,
        formState: { errors },
    } = useForm<LoginFormData>({ resolver: zodResolver(LoginSchemaData) });

    const [flow, setFlow] = useState<FlowResponse>();
    const [_session, setSession] = useAuthContext();

    const onSubmit = async (data: LoginFormData) => {
        let validFlow;

        // Start the flow if needed
        try {
            if (ShouldGetNewFlow(flow)) {
                validFlow = await StartFlow('login');
                setFlow(validFlow);
            } else {
                validFlow = flow;
            }
        } catch (error) {
            toast('Could not communicate with authentication server!');
            console.log(error);
            return;
        }

        if (!validFlow) {
            toast('Could not communicate with authentication server!');
            return;
        }

        const result = await SubmitLogin(validFlow, data);

        if (result.flowErr || result.genericErr || !result.ok) {
            // You can get the errors directly from kratos, but we can also assume their username/password combo was incorrect
            // const errors = ParseKratosFlowError(result.flowErr);
            // errors.forEach((errorMsg) => toast(errorMsg));
            toast(
                'The provided credentials were invalid, check for spelling mistakes in your username/password.'
            );
            return;
        }

        // Set the actual session
        setSession(result.ok.session);
    };

    return (
        <form className="w-96 grid grid-cols-1" onSubmit={handleSubmit(onSubmit)}>
            <Title>Login</Title>
            <Input
                placeholder="username"
                {...register('username')}
                name="username"
                error={errors?.username}
            />

            <Input
                placeholder="password"
                {...register('password')}
                name="password"
                type={'password'}
                error={errors?.password}
            />

            <Button type="submit">Submit</Button>
        </form>
    );
}

const RegisterSchemaData = z.object({
    email: z.string().email().min(5),
    username: z.string().min(5),
    password: z.string().min(8),
});

/** The Register form component. Contains all the logic needed to actually register a new account */
function RegisterForm() {
    const {
        register,
        handleSubmit,
        formState: { errors },
    } = useForm<RegisterFormData>({ resolver: zodResolver(RegisterSchemaData) });

    const [flow, setFlow] = useState<FlowResponse>();
    const [_session, setSession] = useAuthContext();

    const onSubmit = async (data: RegisterFormData) => {
        let validFlow;

        // Start the flow if needed
        try {
            if (ShouldGetNewFlow(flow)) {
                validFlow = await StartFlow('registration');
                setFlow(validFlow);
            } else {
                validFlow = flow;
            }
        } catch (error) {
            toast('Could not communicate with authentication server!');
            console.log(error);
            return;
        }

        if (!validFlow) {
            toast('Could not communicate with authentication server!');
            return;
        }

        const result = await SubmitRegistration(validFlow, data);

        if (result.flowErr || result.genericErr || !result.ok) {
            // You can get the errors directly from kratos, but we can also assume their username/password combo was incorrect
            if (result.flowErr) {
                const errors = ParseKratosFlowError(result.flowErr);
                errors.forEach((errorMsg) => toast(errorMsg));
            } else {
                toast(
                    'The provided credentials were invalid, check for spelling mistakes in your username/password.'
                );
            }
            return;
        }

        // Set the session in the browser
        setSession(result.ok.session);
    };

    return (
        <form className="w-96 grid grid-cols-1" onSubmit={handleSubmit(onSubmit)}>
            <Title>Register</Title>
            <Input placeholder="email" {...register('email')} name="email" error={errors?.email} />
            <Input
                placeholder="username"
                {...register('username')}
                name="username"
                error={errors?.username}
            />
            <Input
                placeholder="password"
                {...register('password')}
                name="password"
                type={'password'}
                error={errors?.password}
            />

            <Button type="submit">Submit</Button>
        </form>
    );
}
