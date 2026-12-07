import { Component, type ErrorInfo, type ReactNode } from "react";

export default class MatchReportBoundary extends Component<
  { children: ReactNode; onRecover: () => void },
  { failed: boolean }
> {
  state = { failed: false };

  static getDerivedStateFromError() {
    return { failed: true };
  }

  componentDidCatch(error: Error, info: ErrorInfo) {
    console.error("The match report could not be rendered", error, info);
  }

  render() {
    if (!this.state.failed) return this.props.children;

    return (
      <section className="empty-state" role="alert">
        <p>THE MATCH DISPLAY LOST ITS PLACE</p>
        <button onClick={this.props.onRecover}>SHOW SAVED RESULT</button>
      </section>
    );
  }
}
