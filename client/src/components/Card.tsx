import styles from '../../styles/components/Card.module.scss';

interface CardProps {
    children?:
    | React.ReactNode
    | React.ReactNode[];
}

export function Card(props: CardProps) {
    return <div className={"h-full rounded-xl m-10 p-3 " + styles.card_bg}>
        {props.children}
    </div>;
}
