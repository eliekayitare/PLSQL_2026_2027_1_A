export function Button({ children, variant = "primary", className = "", ...props }) {
  return (
    <button className={`btn btn-${variant} ${className}`} {...props}>
      {children}
    </button>
  );
}
export function Icon({ name, className = "" }) {
  return <i aria-hidden="true" className={`bi bi-${name} ${className}`} />;
}
