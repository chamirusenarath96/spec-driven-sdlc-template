import { render, screen } from "@testing-library/react";
import { expect, test, vi } from "vitest";
import ErrorPage from "@/app/error";
import NotFound from "@/app/not-found";
import Home from "@/app/page";

test("the start page says the app is running and links to the docs", () => {
  render(<Home />);
  expect(screen.getByRole("main")).toBeVisible();
  expect(screen.getByRole("heading", { level: 1 })).toHaveTextContent("Your app is running");
  expect(screen.getByRole("link", { name: "Read the docs" })).toHaveAttribute("href", expect.stringMatching(/^https:.*\/docs$/));
});

test("an unknown address leads back to the start page", () => {
  render(<NotFound />);
  expect(screen.getByRole("heading", { level: 1 })).toHaveTextContent("Page not found");
  expect(screen.getByRole("link")).toHaveAttribute("href", "/");
});

test("after an error the person can try again", () => {
  vi.spyOn(console, "error").mockImplementation(() => {});
  const retry = vi.fn();
  render(<ErrorPage error={new Error("secret detail")} retry={retry} />);
  expect(screen.getByRole("heading", { level: 1 })).toHaveTextContent("Something went wrong");
  expect(screen.queryByText(/secret detail/)).toBeNull();
  screen.getByRole("button", { name: "Try again" }).click();
  expect(retry).toHaveBeenCalledOnce();
});
