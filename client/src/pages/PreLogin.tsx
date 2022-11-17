import { useState } from "react";
import { useForm } from "react-hook-form";
import Input from "../components/Input";
import { z } from "zod";
import { zodResolver } from "@hookform/resolvers/zod";
import Button from "../components/Button";

const schema = z.object({
  firstName: z.string().min(5),
  lastName: z.string().max(5),
});

type FormData = {
  firstName: string;
  lastName: string;
};

export function PreLogin() {
  const [mode, setMode] = useState<"login" | "register">("login");
  const {
    register,
    handleSubmit,
    watch,
    formState: { errors },
  } = useForm<FormData>({ resolver: zodResolver(schema) });

  const onSubmit = (data: FormData) => {
    console.log("submitted: ");
    console.log(data);
  };

  return (
    <form onSubmit={handleSubmit(onSubmit)}>
      <Input
        defaultValue="First Name"
        {...register("firstName")}
        name="firstName"
        error={errors?.firstName}
      />

      <Input
        defaultValue="Last Name"
        {...register("lastName")}
        name="lastName"
        error={errors.lastName}
      />

      <Button type="submit">Submit 2</Button>
    </form>
  );
}
