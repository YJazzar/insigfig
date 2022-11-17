
interface TypographyText {
    children: string;
}

export function Title(props: TypographyText) {
    return <h1 className="primary-text px-2 text-2xl">{props.children}</h1>
}

export function Text(props: TypographyText) {
    return <span className="">{props.children}</span>
}