export type Variant = {
  key: string;
  attributes: Record<string, string>;
  price: number;
  stock: number;
};

export type ProductOption = { name: string; values: string[] };

export type Product = {
  id: string;
  name: string;
  description: string;
  category: string;
  images: string[];
  price: number;
  fromPrice: number;
  stock: number;
  options: ProductOption[];
  variants: Variant[];
  updatedAt: number;
};

export type HeroBanner = {
  image: string;
  title: string;
  subtitle: string;
  product1: { id: string; image: string };
  product2: { id: string; image: string };
};
