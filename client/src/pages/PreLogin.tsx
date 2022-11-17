import { useState } from "react";
import { useForm } from "react-hook-form";
import Input from "../components/Input";
import { z } from "zod";
import { zodResolver } from "@hookform/resolvers/zod";
import Button from "../components/Button";
import { Title } from "../components/Text";

type FormMode = "login" | "register";

export function PreLogin() {
  const [mode, setMode] = useState<FormMode>("login");

  return (
    <div className="flex flex-col items-center justify-center h-screen w-full">
      <div className="border-2 p-5 rounded-lg m-auto">
        {mode === "login" && (
          <>
            <LoginForm />
            <a
              className="pt-2 inline-block"
              onClick={() => setMode("register")}
            >
              Create account?
            </a>
          </>
        )}
        {mode === "register" && (
          <>
            <RegisterForm />
            <a className="pt-2 inline-block" onClick={() => setMode("login")}>
              Already have an account?
            </a>
          </>
        )}
      </div>
    </div>
  );
}

type LoginFormData = {
  username: string;
  password: string;
};

const LoginSchemaData = z.object({
  username: z.string().min(5),
  password: z.string().min(5),
});

function LoginForm() {
  const {
    register,
    handleSubmit,
    formState: { errors },
  } = useForm<LoginFormData>({ resolver: zodResolver(LoginSchemaData) });

  const onSubmit = (data: LoginFormData) => {
    console.log("submitted: ");
    console.log(data);
  };

  return (
    <form
      className="w-96 grid grid-cols-1"
      onSubmit={handleSubmit(onSubmit)}
    >
      <Title>Login</Title>
      <Input
        placeholder="username"
        {...register("username")}
        name="firstName"
        error={errors?.username}
      />

      <Input
        placeholder="password"
        {...register("password")}
        name="password"
        type={"password"}
        error={errors?.password}
      />

      <Button type="submit">Submit</Button>
    </form>
  );
}

type RegisterFormData = {
  email: string;
  username: string;
  password: string;
};

const RegisterSchemaData = z.object({
  email: z.string().email().min(5),
  username: z.string().min(5),
  password: z.string().min(5),
});

function RegisterForm() {
  const {
    register,
    handleSubmit,
    formState: { errors },
  } = useForm<RegisterFormData>({ resolver: zodResolver(RegisterSchemaData) });

  const onSubmit = (data: RegisterFormData) => {
    console.log("submitted: ");
    console.log(data);
  };

  return (
    <form className="w-96 grid grid-cols-1" onSubmit={handleSubmit(onSubmit)}>
      <Title>Register</Title>
      <Input
        placeholder="email"
        {...register("email")}
        name="email"
        error={errors?.email}
        />
      <Input
        placeholder="username"
        {...register("username")}
        name="firstName"
        error={errors?.username}
        />

      <Input
        placeholder="password"
        {...register("password")}
        name="password"
        type={"password"}
        error={errors?.password}
      />

      <Button type="submit">Submit</Button>
    </form>
  );
}
