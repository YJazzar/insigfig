import React, { ForwardedRef, RefObject } from 'react';
import styles from '../../styles/components/Button.module.scss';

export interface ButtonProps extends React.DetailedHTMLProps<React.ButtonHTMLAttributes<HTMLButtonElement>, HTMLButtonElement> {
    isLoading?: boolean;
}

const Button = React.forwardRef((props: ButtonProps, ref: ForwardedRef<HTMLButtonElement>) => {
    const { children, className, isLoading, ...restProps } = props;

    return (
        <button ref={ref} disabled={isLoading || restProps.disabled} className={'c_button'} {...restProps} >
            {children}
        </button>
    );
});

export default Button;



