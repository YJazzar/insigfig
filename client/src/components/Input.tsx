import React, { ForwardedRef } from 'react';

export interface InputProps extends React.DetailedHTMLProps<React.InputHTMLAttributes<HTMLInputElement>, HTMLInputElement> {
    error?: { message?: string };
}

/**
 * Recommended to pass in the error object defined by react-hook-form
 */
const Input = React.forwardRef((props: InputProps, ref: ForwardedRef<HTMLInputElement>) => {
    const {children, className: passedClassNames, error, ...restProps } = props;

    return (
        <>
            <input
                className={`c_input ${passedClassNames}`}
                ref={ref}
                {...restProps}
            >
                {children}
            </input>
            <InputError message={error?.message} />
        </>
    );
});
export default Input;

export interface InputErrorProps extends React.DetailedHTMLProps<React.HTMLAttributes<HTMLSpanElement>, HTMLSpanElement> {
    message?: string;
}

const InputError = React.forwardRef((props: InputErrorProps, ref: ForwardedRef<HTMLSpanElement>) => {
    const { children, className, message, ...restProps } = props;

    if (!message) {
        return <></>;
    }

    return (
        <span
            className='primary-error px-2'
            ref={ref}
            {...restProps}
        >
            {props.message}
        </span>
    );
});

